#!/usr/bin/env python3
"""Write Willi's hand-scheduled 68k routines: m68k/68020-040/*.s, m68k/68000/*.s, m68k/layout.h.

The routines (15 Dec 2026) are generated rather than typed so that the unrolled step tables come
from the same numbers as the C (movegen.c's knight_steps, king_steps, bishop_steps, rook_steps)
and the Board offsets are written in one place. The C side checks those offsets against
offsetof() (asm68k_layout_ok() in movegen.c, called by main() and uci_loop() in a build with
ASM68K) and the engine refuses to run on a mismatch. Each routine names, in its header, the C
function it must equal; c/asm68k.h lists the switches.

Two sets:
  68020-040/  the 68020, 68030, 68040 and 68060 (scaled index, 32-bit mulsl/divsl, extbl; no
              bit fields, no FPU, no 64-bit multiply or divide). Syntax: NeXT's MIT-style 68k
              assembler, as NeXT cc 2.7.2.1 emits it (`movel a0@(4,d1:l:4),d0`, `jne`,
              `moveml #mask,sp@-`); GNU as reads it with --register-prefix-optional.
  68000/      the 68000 and 68010, translated by to68000.py; syntax of the D-NIX 5.3 assembler
              of the DIAB DS90.

  python3 m68k/gen/gen_asm68k.py              writes both sets and layout.h in place
  python3 m68k/gen/gen_asm68k.py --out DIR    writes them under DIR instead (DIR/68020-040,
                                              DIR/68000, DIR/layout.h), for the check that
                                              the committed files are the generator's output

Our own code, MIT licence.
"""
import os
import re

M68K = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))   # willi/m68k

# Board layout (c/board.h), bytes; checked by asm68k_layout_ok().
# Since 17 Dec 2026 the undo record's state (castle .. rook_files, twelve words) lies together,
# in the record's order, from B_CASTLE on: one MOVEM copies it on the 68000.
LAYOUT = {"B_SQ": 192, "B_SIDE": 896, "B_FULLMOVE": 900, "B_KING": 904, "B_PLIST": 912,
          "B_PCOUNT": 1040, "B_PIDX": 1048, "B_CASTLE": 1560, "B_EP": 1564, "B_FIFTY": 1568,
          "B_KEY": 1572, "B_PSQ": 1580, "B_PHASE": 1588, "B_PKEY": 1592, "B_ROOKF": 1600,
          "B_COUNT": 1608, "B_PLY": 1672, "B_HIST": 1676, "UNDO_SIZE": 60,
          "B_UNDO": 1608}            # count[EMPTY]: the place of the next undo record (board.h, UNDO_AT)
# EvalWeights (eval.h), bytes; PawnEntry (eval.c) as NeXT cc lays it out (ints 2-aligned:
# 38 bytes; a host compiler makes it 40). Both checked by eval_asm_layout_ok() in eval.c.
W_OFF = {"doubled_mg": 28, "doubled_eg": 32, "isolated_mg": 36, "isolated_eg": 40,
         "passed_mg": 44, "passed_eg": 76, "bishop_pair_mg": 108, "bishop_pair_eg": 112, "rook_open_mg": 116, "rook_open_eg": 120,
         "rook_half_mg": 124, "rook_half_eg": 128, "shield_two": 132, "shield_none": 136,
         "tempo": 148}
PE = {"lo": 0, "hi": 4, "mg": 8, "eg": 12, "files": 16, "used": 18, "npass": 19, "passer": 21,
      "size": 38}
# search.c's QsEnv: what the quiescence routine reads and calls (17 Dec 2026), checked at start-up.
QS = {"b": 0, "stop": 4, "seldepth": 8, "nodes_lo": 12, "nodes_hi": 16, "evaluate": 20,
      "gives_check": 24, "make": 28, "unmake": 32, "gen_captures": 36, "see_ge": 40, "legal": 44,
      "poll": 48, "evasions": 52, "insufficient": 56, "in_check": 60, "opt_delta": 64,
      "opt_see_qs": 68, "poll_mask": 72, "evasions_tt": 76}
# tt.h TTEntry, bytes, and its mate bound (22 Dec 2026), checked by qs_layout_ok().
TT = {"check": 0, "move": 4, "score": 8, "eval": 10, "depth": 12, "bound": 13, "age": 14, "size": 16}
MATE_BOUND = 29000
# movegen.h's CheckInfo, bytes (17 Dec 2026), checked by asm68k_layout_ok().
CI = {"checkers": 0, "checker": 4, "npins": 8, "pin_sq": 12, "pin_dir": 44, "size": 76}
# The Undo record (board.h): move 0, captured 4, capslot 8, castle 12, ep 16, fifty 20,
# key 24/28, psq 32/36, phase 40, pkey 44/48, rook_files 52/56.

KNIGHT = [33, 31, 18, 14, -14, -18, -31, -33]
KING = [1, -1, 16, -16, 15, -15, 17, -17]
BISHOP = [15, 17, -15, -17]
ROOK = [1, -1, 16, -16]
QUEEN = KING        # slider_steps[QUEEN] is king_steps: lines first, then diagonals

F_CAPTURE = 1 << 17
Q_PROMO = 5 << 14   # QUEEN << 14
F_EP = 2 << 17

SAVE, RESTORE, NSAVE = "#0x3f3e", "#0x7cfc", 11     # d2-d7/a2-a6

# The 68000 set (15 Dec 2026, first for the DIAB DS90's MC68010): the same routines,
# translated by to68000.py. Where the translator cannot express a 68040 operand on the
# 68000 (an index displacement beyond 8 bits, a scaled index whose register lives on), the
# generator writes a 68000 form of that one site under T68000; the 68040 text is unchanged.
T68000 = False


def enemy_test(a, src, skip):
    """d0 = cell; jump to skip unless it holds an enemy piece (codes d6 .. d6+5)."""
    a("\tmovel %s,d0" % src)
    a("\tsubl d6,d0")
    a("\tcmpl #5,d0")
    a("\tjhi %s" % skip)


def gencap():
    """int gen_captures_68k(const Board *b, u32 *moves): movegen.c's gen_captures()."""
    L = []
    a = L.append
    # NeXT cc runs the C preprocessor over .s files: no apostrophes in these comments.
    a("| gen_captures_68k(b, moves): the pseudo-legal captures, en passant captures and queen")
    a("| promotions of the side to move, in exactly the order of gen_captures_c() in movegen.c:")
    a("| piece list order; per pawn: push-promotion, capture left, capture right, en passant; per")
    a("| piece the steps or rays in the order of the C tables. Returns the count. Generated by")
    a("| m68k/gen/gen_asm68k.py; do not edit.")
    a("| a0 squares (SQUARES(b)), a1 out, a2 piece list, a3 cell of from, a4 ray cell or pawn")
    a("| target, a5 out start, a6 step base word (from<<7 or from or F_CAPTURE); d1 from, d2 ray")
    a("| base word (from or F_CAPTURE), d3 ep, d4 last rank, d5 pawn step, d6 first enemy code")
    a("| (them*8 + 1), d7 pieces left - 1. A move: from, to<<7, promo<<14, flags<<17, or-ed.")
    a("\t.text")
    a("\t.align 1")
    a("\t.globl _gen_captures_68k")
    a("_gen_captures_68k:")
    a("\tmoveml %s,sp@-" % SAVE)
    a("\tmovel sp@(%d),a4" % (4 + 4 * NSAVE))
    a("\tmovel sp@(%d),a1" % (8 + 4 * NSAVE))
    a("\tmovel a1,a5")
    a("\tlea a4@(%d),a0" % LAYOUT["B_SQ"])
    a("\tmovel a4@(%d),d0" % LAYOUT["B_SIDE"])
    a("\tmovel a4@(%d),d3" % LAYOUT["B_EP"])
    if T68000:                              # a2 is free until the piece list below
        a("\tlea a4@(%d),a2" % LAYOUT["B_PCOUNT"])
        a("\tmovel a2@(0,d0:l:4),d7")
    else:
        a("\tmovel a4@(%d,d0:l:4),d7" % LAYOUT["B_PCOUNT"])
    a("\tmovel d0,d1")
    a("\tasll #6,d1")
    a("\tlea a4@(%d,d1:l),a2" % LAYOUT["B_PLIST"])
    a("\tmovel d0,d6")
    a("\teorw #1,d6")
    a("\tasll #3,d6")
    a("\taddql #1,d6")
    a("\ttstl d0")
    a("\tjne Lgc_black")
    a("\tmoveq #16,d5")
    a("\tmoveq #7,d4")
    a("\tjra Lgc_go")
    a("Lgc_black:")
    a("\tmoveq #-16,d5")
    a("\tmoveq #0,d4")
    a("Lgc_go:")
    a("\tsubql #1,d7")
    a("\tjmi Lgc_done")
    a("Lgc_piece:")
    a("\tmovel a2@+,d1")
    a("\tlea a0@(0,d1:l:4),a3")
    a("\tmovel #%d,d2" % F_CAPTURE)
    a("\torl d1,d2")
    a("\tmovel d1,d0")
    a("\tasll #7,d0")
    a("\torl d2,d0")
    a("\tmovel d0,a6")
    a("\tmovel a3@,d0")
    a("\tandw #7,d0")
    a("\tcmpw #1,d0")
    a("\tjeq Lgc_pawn")
    a("\tcmpw #2,d0")
    a("\tjeq Lgc_knight")
    a("\tcmpw #3,d0")
    a("\tjeq Lgc_bishop")
    a("\tcmpw #4,d0")
    a("\tjeq Lgc_rook")
    a("\tcmpw #5,d0")
    a("\tjeq Lgc_queen")
    # 6: the king
    for name, steps in (("king", KING), ("knight", KNIGHT)):
        if name == "knight":
            a("Lgc_knight:")
        for i, st in enumerate(steps):
            lab = "Lgc_%s_%d" % (name, i)
            enemy_test(a, "a3@(%d)" % (4 * st), lab)
            a("\tmovel #%d,d0" % (st * 128))
            a("\taddl a6,d0")
            a("\tmovel d0,a1@+")
            a(lab + ":")
        a("\tjra Lgc_next")
    for name, dirs in (("bishop", BISHOP), ("rook", ROOK), ("queen", QUEEN)):
        a("Lgc_%s:" % name)
        for i, d in enumerate(dirs):
            walk, lab = "Lgc_%s_w%d" % (name, i), "Lgc_%s_%d" % (name, i)
            a("\tmovel a3,a4")
            a(walk + ":")
            a("\taddaw #%d,a4" % (4 * d))
            a("\ttstl a4@")
            a("\tjeq %s" % walk)
            enemy_test(a, "a4@", lab)
            a("\tmovel a4,d0")
            a("\tsubl a0,d0")
            a("\tasll #5,d0")               # (cell offset / 4) << 7
            a("\torl d2,d0")
            a("\tmovel d0,a1@+")
            a(lab + ":")
        a("\tjra Lgc_next")
    a("Lgc_pawn:")
    a("\tmovel d1,d0")
    a("\taddl d5,d0")                       # to = from + fwd
    a("\tmovel d0,a4")
    a("\tasrl #4,d0")
    a("\tcmpl d4,d0")
    a("\tjne Lgc_pawn_plain")
    a("\tmovel a4,d0")                      # promotion rank: the push first
    a("\ttstl a0@(0,d0:l:4)")
    a("\tjne Lgc_pp")
    if T68000:                              # the index was shifted in place: reload
        a("\tmovel a4,d0")
    a("\tasll #7,d0")
    a("\torl d1,d0")
    a("\torl #%d,d0" % Q_PROMO)
    a("\tmovel d0,a1@+")
    a("Lgc_pp:")
    for promo, tag in ((True, "pp"), (False, "pc")):
        if not promo:
            a("Lgc_pawn_plain:")
        for side, off in (("l", -1), ("r", 1)):
            lab = "Lgc_%s_%s" % (tag, side)
            a("\tmovel a4,d0")
            enemy_test(a, "a0@(%d,d0:l:4)" % (4 * off), lab)
            a("\tmovel a4,d0")
            a("\taddql #1,d0" if off == 1 else "\tsubql #1,d0")
            a("\tasll #7,d0")
            a("\torl d2,d0")
            if promo:
                a("\torl #%d,d0" % Q_PROMO)
            a("\tmovel d0,a1@+")
            a(lab + ":")
        if promo:
            a("\tjra Lgc_next")             # no en passant onto the last rank
    a("\tcmpl #127,d3")                     # NO_SQ
    a("\tjeq Lgc_next")
    a("\tmovel a4,d0")
    a("\tsubql #1,d0")
    a("\tcmpl d3,d0")
    a("\tjeq Lgc_ep")
    a("\taddql #2,d0")
    a("\tcmpl d3,d0")
    a("\tjne Lgc_next")
    a("Lgc_ep:")
    a("\tmovel d3,d0")
    a("\tasll #7,d0")
    a("\torl d1,d0")
    a("\torl #%d,d0" % (F_CAPTURE | F_EP))
    a("\tmovel d0,a1@+")
    a("Lgc_next:")
    a("\tdbra d7,Lgc_piece")
    a("Lgc_done:")
    a("\tmovel a1,d0")
    a("\tsubl a5,d0")
    a("\tasrl #2,d0")
    a("\tmoveml sp@+,%s" % RESTORE)
    a("\trts")
    return "\n".join(L) + "\n"


def gencap000(scaled=False):
    """int gen_captures_68k(const Board *b, u32 *moves) for the 68000 and 68010, written for them
    (17 Dec 2026) rather than translated: movegen.c's gen_captures(), the same moves in the same
    order. What the translation paid for, this form avoids:
      - one copy of the piece loop for each side, so that the pawn's direction, its promotion
        rank and the piece codes are constants, and a pawn's targets are fixed displacements
        from its own cell;
      - the enemy test reads the cell's low byte and tests it in a bit mask of the enemy's
        piece codes (BTST Dn,Dm: 6 clocks) instead of subtracting and comparing a long word;
      - a pawn, which seldom captures, builds its move word only when it emits one; the other
        pieces build theirs once, and a step's move is one LEA from it."""
    L = []
    a = L.append
    a("| gen_captures_68k(b, moves) for the 68000: movegen.c gen_captures(), the same moves in the")
    a("| same order. Generated by m68k/gen/gen_asm68k.py; do not edit.")
    a("| a0 squares, a1 out, a2 piece list, a3 cell of from, a4 ray cell or move, a5 out start,")
    a("| a6 the piece move word (from<<7 or from or F_CAPTURE); d1 from, d2 from or F_CAPTURE,")
    a("| d3 en passant square, d6 the enemy piece codes as a bit mask, d7 pieces left - 1.")
    a("\t.text")
    a("\t.align 1")
    a("\t.globl _gen_captures_68k")
    a("_gen_captures_68k:")
    a("\tmoveml %s,sp@-" % SAVE)
    a("\tmovel sp@(%d),a4" % (4 + 4 * NSAVE))
    a("\tmovel sp@(%d),a1" % (8 + 4 * NSAVE))
    a("\tmovel a1,a5")
    a("\tlea a4@(%d),a0" % LAYOUT["B_SQ"])
    a("\tmovel a4@(%d),d3" % LAYOUT["B_EP"])
    a("\ttstl a4@(%d)" % LAYOUT["B_SIDE"])
    a("\tjne Lgc_b_start")
    for c, col in ((0, "w"), (1, "b")):
        F = 16 if c == 0 else -16
        own = 8 * c
        mask = 0x7E00 if c == 0 else 0x7E             # the enemy's codes 1-6 (+8 for Black)
        a("Lgc_%s_start:" % col)
        a("\tmovel a4@(%d),d7" % (LAYOUT["B_PCOUNT"] + 4 * c))
        a("\tlea a4@(%d),a2" % (LAYOUT["B_PLIST"] + 64 * c))
        a("\tmovel #%d,d6" % mask)
        a("\tsubql #1,d7")
        a("\tjmi Lgc_done")
        a("Lgc_%s_piece:" % col)
        a("\tmovel a2@+,d1")
        if scaled:                                      # the 68020's scaled index
            a("\tlea a0@(0,d1:l:4),a3")
        else:
            a("\tmovel d1,d0")
            a("\taddw d0,d0")
            a("\taddw d0,d0")
            a("\tlea a0@(0,d0:l),a3")
        a("\tmoveb a3@(3),d0")
        a("\tcmpb #%d,d0" % (own + 1))
        a("\tjeq Lgc_%s_pawn" % col)
        a("\tmovel d1,d2")                              # the move words of a piece
        a("\tbset #17,d2")
        a("\tmovel d1,d4")
        a("\tlslw #7,d4")
        a("\torl d2,d4")
        a("\tmovel d4,a6")
        for kind, name in ((2, "knight"), (3, "bishop"), (4, "rook"), (5, "queen")):
            a("\tcmpb #%d,d0" % (own + kind))
            a("\tjeq Lgc_%s_%s" % (col, name))
        for name, steps in (("king", KING), ("knight", KNIGHT)):
            if name == "knight":
                a("Lgc_%s_knight:" % col)
            for i, st in enumerate(steps):
                lab = "Lgc_%s_%s_%d" % (col, name, i)
                a("\tmoveb a3@(%d),d0" % (4 * st + 3))
                a("\tbtst d0,d6")
                a("\tjeq %s" % lab)
                a("\tlea a6@(%d),a4" % (st * 128))
                a("\tmovel a4,a1@+")
                a(lab + ":")
            a("\tjra Lgc_%s_next" % col)
        for name, dirs in (("bishop", BISHOP), ("rook", ROOK), ("queen", QUEEN)):
            a("Lgc_%s_%s:" % (col, name))
            for i, d in enumerate(dirs):
                walk, lab = "Lgc_%s_%s_w%d" % (col, name, i), "Lgc_%s_%s_%d" % (col, name, i)
                a("\tmovel a3,a4")
                a(walk + ":")
                a("\tlea a4@(%d),a4" % (4 * d))
                a("\ttstl a4@")
                a("\tjeq %s" % walk)
                a("\tmoveb a4@(3),d0")
                a("\tbtst d0,d6")
                a("\tjeq %s" % lab)
                a("\tmovel a4,d0")
                a("\tsubl a0,d0")
                a("\tlslw #5,d0")                       # (cell offset / 4) << 7
                a("\torl d2,d0")
                a("\tmovel d0,a1@+")
                a(lab + ":")
            a("\tjra Lgc_%s_next" % col)

        def pawn_move(add, tag):
            """emit from | (from + add) << 7 | ... : add holds the target offset and the flags."""
            a("\tmovel d1,d0")
            a("\tlslw #7,d0")
            a("\torw d1,d0")
            a("\taddl #%d,d0" % add)
            a("\tmovel d0,a1@+")

        a("Lgc_%s_pawn:" % col)
        if c == 0:
            a("\tcmpw #96,d1")                          # rank 6: the next move promotes
            a("\tjcs Lgc_%s_plain" % col)
        else:
            a("\tcmpw #32,d1")                          # rank 1
            a("\tjcc Lgc_%s_plain" % col)
        a("\ttstl a3@(%d)" % (4 * F))
        a("\tjne Lgc_%s_pcap" % col)
        pawn_move(F * 128 + Q_PROMO, "push")
        a("Lgc_%s_pcap:" % col)
        for promo, tag in ((True, "pp"), (False, "pc")):
            if not promo:
                a("Lgc_%s_plain:" % col)
            for side, off in (("l", F - 1), ("r", F + 1)):
                lab = "Lgc_%s_%s_%s" % (col, tag, side)
                a("\tmoveb a3@(%d),d0" % (4 * off + 3))
                a("\tbtst d0,d6")
                a("\tjeq %s" % lab)
                pawn_move(off * 128 + F_CAPTURE + (Q_PROMO if promo else 0), tag)
                a(lab + ":")
            if promo:
                a("\tjra Lgc_%s_next" % col)            # no en passant onto the last rank
        a("\tcmpl #127,d3")                             # NO_SQ
        a("\tjeq Lgc_%s_next" % col)
        a("\tmovel d1,d0")
        a("\taddl #%d,d0" % (F - 1))
        a("\tcmpl d3,d0")
        a("\tjeq Lgc_%s_ep" % col)
        a("\taddql #2,d0")
        a("\tcmpl d3,d0")
        a("\tjne Lgc_%s_next" % col)
        a("Lgc_%s_ep:" % col)
        a("\tmovel d3,d0")
        a("\tlslw #7,d0")
        a("\torw d1,d0")
        a("\torl #%d,d0" % (F_CAPTURE | F_EP))
        a("\tmovel d0,a1@+")
        a("Lgc_%s_next:" % col)
        a("\tdbra d7,Lgc_%s_piece" % col)
        a("\tjra Lgc_done")
    a("Lgc_done:")
    a("\tmovel a1,d0")
    a("\tsubl a5,d0")
    a("\tlsrl #2,d0")
    a("\tmoveml sp@+,%s" % RESTORE)
    a("\trts")
    return "\n".join(L) + "\n"


def pawn_tests(a, tag, e1, e2, o1, o2):
    """Enemy pawns on e1/e2 (cheaper than anything but a pawn), own pawns on o1/o2."""
    for i, off in enumerate((e1, e2)):
        lab = "Lep_%se%d" % (tag, i)
        a(("\tcmpb a0@(%d),d6" % (4 * off + 3)) if T68000 else ("\tcmpl a0@(%d),d6" % (4 * off)))
        a("\tjne %s" % lab)
        a("\tcmpl _piece_value+4,d7")          # PAWN
        a("\tjgt Lep_yes")
        a("\tmoveq #1,d4")
        a(lab + ":")
    for i, off in enumerate((o1, o2)):
        lab = "Lep_%so%d" % (tag, i)
        a(("\tcmpb a0@(%d),d1" % (4 * off + 3)) if T68000 else ("\tcmpl a0@(%d),d1" % (4 * off)))
        a("\tjne %s" % lab)
        a("\tmoveq #1,d5")
        a(lab + ":")


def slider_tests(a, tag, dirs, kind, value):
    """The first piece on each ray: an enemy of this kind (cheaper test), an enemy queen, or
    an own piece of this kind or a queen. The margin (OFF) matches none of them."""
    for i, d in enumerate(dirs):
        walk, lab = "Lep_%sw%d" % (tag, i), "Lep_%s%d" % (tag, i)
        a("\tmovel a0,a1")
        a(walk + ":")
        a(("\tlea a1@(%d),a1" % (4 * d)) if T68000 else ("\taddaw #%d,a1" % (4 * d)))
        a("\tmovel a1@,d0")
        a("\tjeq %s" % walk)
        a("\tmovel d0,d1")
        a("\tsubl d2,d1")                      # enemy kind, if an enemy
        a(("\tcmpw #" if T68000 else "\tcmpl #") + "%d,d1" % kind)
        a("\tjne %s_q" % lab)
        a("\tcmpl %s,d7" % value)
        a("\tjgt Lep_yes")
        a("\tmoveq #1,d4")
        a("\tjra %s" % lab)
        a("%s_q:" % lab)
        a(("\tcmpw #" if T68000 else "\tcmpl #") + "5,d1")
        a("\tjne %s_o" % lab)
        a("\tmoveq #1,d4")
        a("\tjra %s" % lab)
        a("%s_o:" % lab)
        a("\tsubl d3,d0")                      # own kind, if own
        a(("\tcmpw #" if T68000 else "\tcmpl #") + "%d,d0" % kind)
        a("\tjeq %s_y" % lab)
        a(("\tcmpw #" if T68000 else "\tcmpl #") + "5,d0")
        a("\tjne %s" % lab)
        a("%s_y:" % lab)
        a("\tmoveq #1,d5")
        a(lab + ":")


def swap_regs(text, pairs):
    """Rename registers in routine text, all pairs at once (a2<->a4 etc.), comments too."""
    tmp = {}
    for k, (x, y) in enumerate(pairs):
        tmp["@R%dX@" % k], tmp["@R%dY@" % k] = y, x
        text = re.sub(r"\b%s\b" % x, "@R%dX@" % k, text)
        text = re.sub(r"\b%s\b" % y, "@R%dY@" % k, text)
    for k, v in tmp.items():
        text = text.replace(k, v)
    return text


def reg_variant(gen, keep=("d4", "d5", "d6", "d7", "a3", "a4", "a5", "a6")):
    """gen() written again as the body of a register entry (docs/ABI.md): saving only the
    registers it uses among those the convention leaves to the caller (d4-d7, a5, a6) or fixes
    (a3, a4), with the argument offsets that follow. Returns the text and the mask of the save."""
    global SAVE, RESTORE, NSAVE
    full = (SAVE, RESTORE, NSAVE)
    used = regs_used(gen())
    regs = [r for r in CALLEE_SAVED if r in used and r in keep]
    pre = sum(1 << (15 - int(r[1])) if r[0] == "d" else 1 << (7 - int(r[1])) for r in regs)
    post = sum(1 << int(r[1]) if r[0] == "d" else 1 << (8 + int(r[1])) for r in regs)
    SAVE, RESTORE, NSAVE = "#0x%x" % pre, "#0x%x" % post, len(regs)
    try:
        text = gen()
    finally:
        SAVE, RESTORE, NSAVE = full
    return text, 4 + 4 * len(regs)


def c_entry(name, args):
    """The C entry of a routine with a register entry: the convention's registers from the
    stack arguments (args: the registers they go to, the board first), then the register entry."""
    L = ["\t.globl _%s" % name, "| the C entry: the convention's registers from the arguments",
         "_%s:" % name, "\tmoveml #0x3038,sp@-"]          # d2-d3, a2-a4
    for k, r in enumerate(args):
        L.append("\tmovel sp@(%d),%s" % (24 + 4 * k, r))
    L += ["\tlea a4@(%d),a3" % LAYOUT["B_SQ"], "\tjbsr _%s_r" % name,
          "\tmoveml sp@+,#0x1c0c", "\trts"]
    return "\n".join(L) + "\n"


def gencap020():
    """gen_captures_68k for the 68020-040 set: the 68000 form (gencap000), its square index
    scaled by the 68020's addressing mode."""
    return gencap000(scaled=True)


def gencap000_r():
    """gen_captures_68k with its register entry _gen_captures_68k_r (a4 board, a3 squares, a0 the
    moves out; the count in d0), and the C entry calling it (17 Dec 2026)."""
    text, arg = reg_variant(gencap000)
    text = text.replace("\t.globl _gen_captures_68k\n_gen_captures_68k:\n",
                        "\t.globl _gen_captures_68k_r\n| the register entry\n_gen_captures_68k_r:\n")
    old = "\tmovel sp@(%d),a4\n\tmovel sp@(%d),a1\n" % (arg, arg + 4)
    assert text.count(old) == 1
    text = text.replace(old, "\tmovel a0,a1\n")
    return text + c_entry("gen_captures_68k", ("a4", "a0"))


def makemove000_r():
    """make_move_68k and unmake_move_68k for the 68000 with register entries (17 Dec 2026):
    _make_move_68k_r (a4 board, d0 the move) and _unmake_move_68k_r (a4 board), a second copy of
    each body beside the C entries, so that the search's C calls pay nothing for them. En
    passant and castling still go to the C, called from the register entry by the C convention."""
    out = minimal_save(makemove000) + minimal_save(unmakemove000)
    mk, arg = reg_variant(makemove000)
    head = ("\tmovel sp@(8),d0\n\tandl #%d,d0\n\tjne _make_move_c\n" % SPECIAL)
    assert mk.count(head) == 1
    mk = mk.replace(head, "\tmovel d0,d1\n\tandl #%d,d1\n\tjne Lmr_c\n" % SPECIAL)
    old = "\tmovel sp@(%d),a0\n\tmovel sp@(%d),d3\n" % (arg, arg + 4)
    assert mk.count(old) == 1
    mk = mk.replace(old, "\tmovel a4,a0\n\tmovel d0,d3\n")
    mk = mk.replace("Lmm_", "Lmr_").replace("_make_move_68k:", "_make_move_68k_r:")
    mk = mk.replace("\t.globl _make_move_68k\n", "\t.globl _make_move_68k_r\n")
    mk += ("Lmr_c:\n\tmovel d0,sp@-\n\tmovel a4,sp@-\n\tjsr _make_move_c\n\taddql #8,sp\n\trts\n")
    um, arg = reg_variant(unmakemove000)
    old = "\tmovel sp@(4),a0\n"
    assert um.count(old) == 1
    um = um.replace(old, "\tmovel a4,a0\n")
    assert um.count("\tjne _unmake_move_c\n") == 1
    um = um.replace("\tjne _unmake_move_c\n", "\tjne Lur_c\n")
    um = um.replace("Lum_", "Lur_").replace("_unmake_move_68k:", "_unmake_move_68k_r:")
    um = um.replace("\t.globl _unmake_move_68k\n", "\t.globl _unmake_move_68k_r\n")
    um += "Lur_c:\n\tmovel a4,sp@-\n\tjsr _unmake_move_c\n\taddql #4,sp\n\trts\n"
    return out + mk + um


def seeatt000():
    """see_attacker_68k for the 68000, under the register convention of docs/ABI.md (17 Dec
    2026): the C entry _see_attacker_68k loads the convention's registers and calls the
    register entry _see_attacker_68k_r (a4 board, a3 squares, d0 s, d1 by, a0 rays; the square
    back in d0), which keeps to d0-d3 and a0-a2 and saves only d4-d7. The body is seeatt()'s
    68000 form with its registers renamed: rays a1 -> a0, cell of s a2 -> a1, ray cell and the
    count base a3 -> a2, squares a0 -> a3."""
    body = seeatt()
    body = swap_regs(body, [])
    # rename squares a0->a3, rays a1->a0, cell a2->a1, ray cell a3->a2 at once
    for k, (x, y) in enumerate((("a0", "a3"), ("a1", "a0"), ("a2", "a1"), ("a3", "a2"))):
        body = re.sub(r"\b%s\b" % x, "@N%d@" % k, body)
    for k, y in enumerate(("a3", "a0", "a1", "a2")):
        body = body.replace("@N%d@" % k, y)
    lines = body.splitlines()
    # the old prologue: moveml, four argument loads, the count base, the squares, the cell of s
    start = next(n for n, l in enumerate(lines) if l.startswith("_see_attacker_68k:"))
    head = lines[:start]
    rest = lines[start + 1:]
    assert rest[0].strip().startswith("moveml") and rest[5].strip().startswith("lea a3@(%d),a2" % LAYOUT["B_COUNT"])
    assert rest[6].strip() == "lea a3@(%d),a3" % LAYOUT["B_SQ"], rest[6]
    rest = rest[8:] if rest[7].strip().startswith("lea a3@(0,d1:l:4),a1") else None
    assert rest is not None
    out = [l for l in head if not l.startswith("\t.globl")]
    out[0:0] = []
    out += ["\t.globl _see_attacker_68k",
            "\t.globl _see_attacker_68k_r",
            "| the C entry: the convention's registers from the arguments",
            "_see_attacker_68k:",
            "\tmoveml #0x3038,sp@-",                        # d2-d3, a2-a4
            "\tmovel sp@(24),a4",
            "\tmovel sp@(28),d0",
            "\tmovel sp@(32),d1",
            "\tmovel sp@(36),a0",
            "\tlea a4@(%d),a3" % LAYOUT["B_SQ"],
            "\tjbsr _see_attacker_68k_r",
            "\tmoveml sp@+,#0x1c0c",
            "\trts",
            "| the register entry",
            "_see_attacker_68k_r:",
            "\tmoveml #0x0f00,sp@-",                        # d4-d7
            "\tmovel d1,d3",
            "\tmovel d0,d1",
            "\tlea a4@(%d),a2" % LAYOUT["B_COUNT"],
            "\tlea a3@(0,d1:l:4),a1"]
    text = "\n".join(out + rest) + "\n"
    text = text.replace("\tmoveml sp@+,#0x0cfc\n", "\tmoveml sp@+,#0xf0\n")
    assert "#0x0cfc" not in text
    return text


def seeatt():
    """int see_attacker_68k(const Board *b, int s, int by, SeeRays *r): see.c's see_attacker().

    The least valuable piece of side 'by' attacking s, the rays remembered in r (front[8] at
    byte 0, start[8] at byte 32), in see_attacker()'s order of choice: pawns, knights, then the
    eight rays in king_steps order (four lines, four diagonals; a bishop on a diagonal returns
    at once, otherwise the first rook, else the first queen), then the king. A front below 0 is
    walked from its start, as in the C (a front on the lower margin is walked again: the same
    square, as there). The 68000 form (17 Dec 2026) compares piece codes on the cell's low byte,
    steps the rays with LEA and compares the small kind and value registers as words.
    """
    L = []
    a = L.append
    B_COUNT = LAYOUT["B_COUNT"]
    a("| see_attacker_68k(b, s, by, r): see.c see_attacker(), the same square and the same rays.")
    a("| Generated by m68k/gen/gen_asm68k.py; do not edit.")
    a("| a0 squares, a1 rays, a2 cell of s, a3 ray cell; d1 s, d3 by*8, d4 lines (queens + rooks),")
    a("| d5 diagonals (queens + bishops), d6 best square, d7 best value (4 rook, 5 queen, 99).")
    a("\t.text")
    a("\t.align 1")
    a("\t.globl _see_attacker_68k")
    a("_see_attacker_68k:")
    a("\tmoveml #0x3f30,sp@-")                 # d2-d7, a2-a3: 8 registers
    a("\tmovel sp@(36),a0")
    a("\tmovel sp@(40),d1")
    a("\tmovel sp@(44),d3")
    a("\tmovel sp@(48),a1")
    a("\tlea a0@(%d),a3" % B_COUNT)            # a3: count[] for now
    a("\tlea a0@(%d),a0" % LAYOUT["B_SQ"])
    a("\tlea a0@(0,d1:l:4),a2")
    a("\tasll #3,d3")
    a("\tlea a3@(0,d3:l:4),a3")                # a3: count[by*8 + kind] at a3@(4*kind)
    a("\tmovel d3,d0")
    a("\taddql #1,d0")                         # own pawn code
    a("\ttstl d3")
    a("\tjne Lsa_pb")
    for off in (-15, -17):
        a(("\tcmpb a2@(%d),d0" % (4 * off + 3)) if T68000 else ("\tcmpl a2@(%d),d0" % (4 * off)))
        a("\tjne Lsa_pw%d" % (-off))
        a("\tmoveq #%d,d0" % off)
        a("\tjra Lsa_rel")
        a("Lsa_pw%d:" % (-off))
    a("\tjra Lsa_kn")
    a("Lsa_pb:")
    for off in (15, 17):
        a(("\tcmpb a2@(%d),d0" % (4 * off + 3)) if T68000 else ("\tcmpl a2@(%d),d0" % (4 * off)))
        a("\tjne Lsa_pb%d" % off)
        a("\tmoveq #%d,d0" % off)
        a("\tjra Lsa_rel")
        a("Lsa_pb%d:" % off)
    a("Lsa_kn:")
    a("\ttstl a3@(8)")                         # knights of 'by'
    a("\tjeq Lsa_rays")
    a("\taddql #1,d0")                         # own knight code
    for i, st in enumerate(KNIGHT):
        a(("\tcmpb a2@(%d),d0" % (4 * st + 3)) if T68000 else ("\tcmpl a2@(%d),d0" % (4 * st)))
        a("\tjne Lsa_n%d" % i)
        a("\tmovel #%d,d0" % st)
        a("\tjra Lsa_rel")
        a("Lsa_n%d:" % i)
    a("Lsa_rays:")
    a("\tmovel a3@(20),d5")                    # queens
    a("\tmovel d5,d4")
    a("\taddl a3@(16),d4")                     # + rooks: lines
    a("\taddl a3@(12),d5")                     # + bishops: diagonals
    a("\tmoveq #127,d6")                       # NO_SQ
    a("\tmoveq #99,d7")
    for i, d in enumerate(KING):
        diagonal = i >= 4
        skip, walk, have = "Lsa_r%d" % i, "Lsa_w%d" % i, "Lsa_h%d" % i
        a("\ttstl %s" % ("d5" if diagonal else "d4"))
        a("\tjeq %s" % skip)
        a("\tmovel a1@(%d),d0" % (4 * i))
        a("\tjge %s" % have)
        a("\tmovel a1@(%d),d0" % (32 + 4 * i))
        a("\tlea a0@(0,d0:l:4),a3")
        a(walk + ":")
        a(("\tlea a3@(%d),a3" % (4 * d)) if T68000 else ("\taddaw #%d,a3" % (4 * d)))
        a("\ttstl a3@")
        a("\tjeq %s" % walk)
        a("\tmovel a3,d0")
        a("\tsubl a0,d0")
        a("\tasrl #2,d0")
        a("\tmovel d0,a1@(%d)" % (4 * i))
        a(have + ":")
        a("\tmovel a0@(0,d0:l:4),d2")
        a("\tsubl d3,d2")                      # own kind, if own (enemy and margin never 3-5)
        if diagonal:
            a("\tcmp%s #3,d2" % ("w" if T68000 else "l"))
            a("\tjeq Lsa_ret")                 # a bishop on a diagonal: at once
        else:
            a("\tcmp%s #4,d2" % ("w" if T68000 else "l"))
            a("\tjne %s_q" % skip)
            a("\tcmp%s #4,d7" % ("w" if T68000 else "l"))
            a("\tjle %s" % skip)
            a("\tmoveq #4,d7")
            a("\tmovel d0,d6")
            a("\tjra %s" % skip)
            a("%s_q:" % skip)
        a("\tcmp%s #5,d2" % ("w" if T68000 else "l"))
        a("\tjne %s" % skip)
        a("\tcmp%s #5,d7" % ("w" if T68000 else "l"))
        a("\tjle %s" % skip)
        a("\tmoveq #5,d7")
        a("\tmovel d0,d6")
        a(skip + ":")
    a("\tmovel d6,d0")
    a("\tcmp%s #127,d0" % ("w" if T68000 else "l"))
    a("\tjne Lsa_ret")
    a("\tmovel d3,d0")
    a("\taddql #6,d0")                         # own king code
    for i, st in enumerate(KING):
        a(("\tcmpb a2@(%d),d0" % (4 * st + 3)) if T68000 else ("\tcmpl a2@(%d),d0" % (4 * st)))
        a("\tjne Lsa_k%d" % i)
        a("\tmoveq #%d,d0" % st)
        a("\tjra Lsa_rel")
        a("Lsa_k%d:" % i)
    a("\tmoveq #127,d0")
    a("\tjra Lsa_ret")
    a("Lsa_rel:")                               # d0 = offset from s
    a("\taddl d1,d0")
    a("Lsa_ret:")
    a("\tmoveml sp@+,#0x0cfc")
    a("\trts")
    return "\n".join(L) + "\n"


# make_move and unmake_move: the common moves in assembly, the rest handed to the C. A move
# with a promotion, en passant or castling (promo bits 14-16, flag bits 18 and 19) goes to
# make_move_c / unmake_move_c unchanged: a jump before anything is saved or written.
# The moves make_move_68k and unmake_move_68k leave to the C: en passant and castling. Promotions
# are the routines' own since 17 Dec 2026 (in the bench they were a tenth of all moves made).
SPECIAL = (2 << 17) | (4 << 17)
PROMO = 7 << 14


def ps_addr(a, piece, square, areg):
    """areg = &piece_sq[piece][square] (16 bytes a record, 128 records a piece; a3 = base)."""
    a("\tmovel %s,d0" % piece)
    a("\tmoveq #11,d6")
    a("\tasll d6,d0")
    a("\tmovel %s,d6" % square)
    a("\tasll #4,d6")
    a("\taddl d6,d0")
    a("\tlea a3@(0,d0:l),%s" % areg)


def makemove(late=False):
    """void make_move_68k(Board *b, u32 m): board.c make_move_c() for the common moves. late: the form for
    WILLI_LATE_SUMS (c/config.h), without the hand-set sums and with the undo record's place read from the board."""
    Lo = LAYOUT
    K0, K1 = Lo["B_KEY"], Lo["B_KEY"] + 4
    L = []
    a = L.append
    a("| make_move_68k(b, m): board.c make_move_c() for every move but en passant and castling")
    a("| (those jump to the C). Generated by m68k/gen/gen_asm68k.py; do not edit.")
    if late:
        a("| For programs with WILLI_LATE_SUMS: no hand-set sums; count[EMPTY] holds the place of the undo record.")
    a("| a0 board, a1 squares, a2 undo record, a3 piece_sq, a4 a5 records; d1 from, d2 to, d3 m,")
    a("| d4 side to move, d5 piece, d7 slot.")
    a("\t.text")
    a("\t.align 1")
    a("\t.globl _make_move_68k")
    a("_make_move_68k:")
    a("\tmovel sp@(8),d0")
    a("\tandl #%d,d0" % SPECIAL)
    a("\tjne _make_move_c")
    a("\tmoveml %s,sp@-" % SAVE)
    a("\tmovel sp@(%d),a0" % (4 + 4 * NSAVE))
    a("\tmovel sp@(%d),d3" % (8 + 4 * NSAVE))
    a("\tlea a0@(%d),a1" % Lo["B_SQ"])
    a("\tlea _piece_sq,a3")
    a("\tmoveq #127,d1")
    a("\tandl d3,d1")
    a("\tmovel d3,d2")
    a("\tlsrl #7,d2")
    a("\tmoveq #127,d0")
    a("\tandl d0,d2")
    a("\tmovel a0@(%d),d4" % Lo["B_SIDE"])
    if late:
        a("\tmovel a0,a2")
        a("\taddal a0@(%d),a2" % Lo["B_UNDO"])
    else:
        a("\tmovel a0@(%d),d0" % Lo["B_PLY"])     # u = &hist[ply]: ply * 60 = ply*64 - ply*4
        a("\tmovel d0,d6")
        a("\tasll #6,d0")
        a("\tasll #2,d6")
        a("\tsubl d6,d0")
        a("\tlea a0@(%d,d0:l),a2" % Lo["B_HIST"])
    a("\tmovel d3,a2@")
    a("\tclrl a2@(4)")
    for src, dst in ((Lo["B_CASTLE"], 12), (Lo["B_EP"], 16), (Lo["B_FIFTY"], 20), (K0, 24),
                     (K1, 28), (Lo["B_PSQ"], 32), (Lo["B_PSQ"] + 4, 36), (Lo["B_PHASE"], 40),
                     (Lo["B_PKEY"], 44), (Lo["B_PKEY"] + 4, 48), (Lo["B_ROOKF"], 52),
                     (Lo["B_ROOKF"] + 4, 56)):
        if not (late and dst in (32, 36)):
            a("\tmovel a0@(%d),a2@(%d)" % (src, dst))
    # the en passant square of the position before: out of the key
    a("\tmovel a0@(%d),d0" % Lo["B_EP"])
    a("\tcmpl #127,d0")
    a("\tjeq Lmm_noep")
    a("\tmoveq #7,d6")
    a("\tandl d6,d0")
    a("\tlea _z_ep_lo,a4")
    a("\tmovel a4@(0,d0:l:4),d6")
    a("\teorl d6,a0@(%d)" % K0)
    a("\tlea _z_ep_hi,a4")
    a("\tmovel a4@(0,d0:l:4),d6")
    a("\teorl d6,a0@(%d)" % K1)
    a("\tmoveq #127,d6")
    a("\tmovel d6,a0@(%d)" % Lo["B_EP"])
    a("Lmm_noep:")
    a("\taddql #1,a0@(%d)" % Lo["B_FIFTY"])
    # a capture: the victim out of the key and off the board (remove_piece)
    a("\tbtst #17,d3")
    a("\tjeq Lmm_nocap")
    a("\tmovel a1@(0,d2:l:4),d5")
    a("\tmovel d5,a2@(4)")
    a("\tmovel a0@(%d,d2:l:4),d7" % Lo["B_PIDX"])
    a("\tmovel d7,a2@(8)")
    ps_addr(a, "d5", "d2", "a4")
    a("\tmovel a4@,d6")
    a("\teorl d6,a0@(%d)" % K0)
    a("\tmovel a4@(4),d6")
    a("\teorl d6,a0@(%d)" % K1)
    if not late:
        a("\tmovel a4@(8),d6")
        a("\tsubl d6,a0@(%d)" % Lo["B_PSQ"])
        a("\tmovel a4@(12),d6")
        a("\tsubl d6,a0@(%d)" % (Lo["B_PSQ"] + 4))
    a("\tlea _phase_weight_of,a5")
    a("\tmovel a5@(0,d5:l:4),d6")
    a("\tsubl d6,a0@(%d)" % Lo["B_PHASE"])
    a("\tsubql #1,a0@(%d,d5:l:4)" % Lo["B_COUNT"])
    a("\tmoveq #7,d6")
    a("\tandl d5,d6")
    a("\tcmpl #1,d6")
    a("\tjne Lmm_cr")
    a("\tmovel a4@,d6")
    a("\teorl d6,a0@(%d)" % Lo["B_PKEY"])
    a("\tmovel a4@(4),d6")
    a("\teorl d6,a0@(%d)" % (Lo["B_PKEY"] + 4))
    a("\tjra Lmm_cl")
    a("Lmm_cr:")
    a("\tcmpl #4,d6")
    a("\tjne Lmm_cl")
    a("\tmoveq #7,d0")                          # rook_files[c] -= 1 << 4*file(to)
    a("\tandl d2,d0")
    a("\tasll #2,d0")
    a("\tmoveq #1,d6")
    a("\tasll d0,d6")
    a("\tmovel d5,d0")
    a("\tlsrl #3,d0")
    a("\tsubl d6,a0@(%d,d0:l:4)" % Lo["B_ROOKF"])
    a("Lmm_cl:")
    a("\tmovel d5,d0")                          # the last of the list into the hole
    a("\tlsrl #3,d0")
    a("\tsubql #1,a0@(%d,d0:l:4)" % Lo["B_PCOUNT"])
    a("\tmovel a0@(%d,d0:l:4),d6" % Lo["B_PCOUNT"])
    a("\tasll #4,d0")
    a("\taddl d0,d6")
    a("\tmovel a0@(%d,d6:l:4),d6" % Lo["B_PLIST"])
    a("\taddl d7,d0")
    a("\tmovel d6,a0@(%d,d0:l:4)" % Lo["B_PLIST"])
    a("\tmovel d7,a0@(%d,d6:l:4)" % Lo["B_PIDX"])
    a("\tclrl a1@(0,d2:l:4)")
    a("\tclrl a0@(%d)" % Lo["B_FIFTY"])
    a("Lmm_nocap:")
    # the moving piece: key, sums, pawn key or rook files (move_piece)
    a("\tmovel a1@(0,d1:l:4),d5")
    ps_addr(a, "d5", "d1", "a4")
    ps_addr(a, "d5", "d2", "a5")
    for areg in ("a4", "a5"):
        a("\tmovel %s@,d6" % areg)
        a("\teorl d6,a0@(%d)" % K0)
        a("\tmovel %s@(4),d6" % areg)
        a("\teorl d6,a0@(%d)" % K1)
    if not late:
        a("\tmovel a5@(8),d6")
        a("\tsubl a4@(8),d6")
        a("\taddl d6,a0@(%d)" % Lo["B_PSQ"])
        a("\tmovel a5@(12),d6")
        a("\tsubl a4@(12),d6")
        a("\taddl d6,a0@(%d)" % (Lo["B_PSQ"] + 4))
    a("\tmoveq #7,d7")
    a("\tandl d5,d7")
    a("\tcmpl #1,d7")
    a("\tjne Lmm_mr")
    for off in (0, 4):
        a("\tmovel a4@(%d),d6" % off)
        a("\teorl d6,a0@(%d)" % (Lo["B_PKEY"] + off))
        a("\tmovel a5@(%d),d6" % off)
        a("\teorl d6,a0@(%d)" % (Lo["B_PKEY"] + off))
    a("\tclrl a0@(%d)" % Lo["B_FIFTY"])
    # A promotion: the pawn that arrived (a5, its record on 'to') leaves again and the new piece
    # q takes its square and its list slot. The C adds the same terms in another order: the key
    # by XOR, the sums by addition, so the board ends the same.
    a("\tmovel d3,d0")
    a("\tandl #%d,d0" % PROMO)
    a("\tjeq Lmm_nopromo")
    a("\tmoveq #14,d6")
    a("\tlsrl d6,d0")                           # the new piece's kind
    a("\tmoveq #8,d7")
    a("\tandl d5,d7")
    a("\torl d0,d7")                            # q = colour | kind
    ps_addr(a, "d7", "d2", "a4")                # a4 = piece_sq[q][to]
    for off, dst in ((0, K0), (4, K1)):
        a("\tmovel a5@(%d),d6" % off)
        a("\teorl d6,a0@(%d)" % dst)
        a("\tmovel a4@(%d),d6" % off)
        a("\teorl d6,a0@(%d)" % dst)
        a("\tmovel a5@(%d),d6" % off)           # the pawn key loses the pawn on 'to' again
        a("\teorl d6,a0@(%d)" % (Lo["B_PKEY"] + off))
    for off, dst in () if late else ((8, Lo["B_PSQ"]), (12, Lo["B_PSQ"] + 4)):
        a("\tmovel a4@(%d),d6" % off)
        a("\tsubl a5@(%d),d6" % off)
        a("\taddl d6,a0@(%d)" % dst)
    a("\tlea _phase_weight_of,a4")
    a("\tmovel a4@(0,d7:l:4),d6")
    a("\tsubl a4@(0,d5:l:4),d6")
    a("\taddl d6,a0@(%d)" % Lo["B_PHASE"])
    a("\tsubql #1,a0@(%d,d5:l:4)" % Lo["B_COUNT"])
    a("\taddql #1,a0@(%d,d7:l:4)" % Lo["B_COUNT"])
    a("\tmoveq #7,d0")
    a("\tandl d7,d0")
    a("\tcmpl #4,d0")
    a("\tjne Lmm_pq")
    a("\tmoveq #7,d0")                          # a new rook: rook_files[c] += 1 << 4*file(to)
    a("\tandl d2,d0")
    a("\tasll #2,d0")
    a("\tmoveq #1,d6")
    a("\tasll d0,d6")
    a("\tmovel d5,d0")
    a("\tlsrl #3,d0")
    a("\taddl d6,a0@(%d,d0:l:4)" % Lo["B_ROOKF"])
    a("Lmm_pq:")
    a("\tmovel d7,d5")                          # the square and the list get q
    a("\tjra Lmm_list")
    a("Lmm_nopromo:")
    a("\tbtst #20,d3")                          # F_DOUBLE: the new en passant square
    a("\tjeq Lmm_list")
    a("\tmovel d1,d0")
    a("\taddl d2,d0")
    a("\tasrl #1,d0")
    a("\tmovel d0,a0@(%d)" % Lo["B_EP"])
    a("\tmoveq #7,d6")
    a("\tandl d6,d0")
    a("\tlea _z_ep_lo,a4")
    a("\tmovel a4@(0,d0:l:4),d6")
    a("\teorl d6,a0@(%d)" % K0)
    a("\tlea _z_ep_hi,a4")
    a("\tmovel a4@(0,d0:l:4),d6")
    a("\teorl d6,a0@(%d)" % K1)
    a("\tjra Lmm_list")
    a("Lmm_mr:")
    a("\tcmpl #4,d7")
    a("\tjne Lmm_mk")
    a("\tmoveq #7,d0")                          # rook_files[c] += 1 << 4*file(to) - 1 << 4*file(from)
    a("\tandl d2,d0")
    a("\tasll #2,d0")
    a("\tmoveq #1,d6")
    a("\tasll d0,d6")
    a("\tmoveq #7,d0")
    a("\tandl d1,d0")
    a("\tasll #2,d0")
    a("\tmoveq #1,d7")
    a("\tasll d0,d7")
    a("\tsubl d7,d6")
    a("\tmovel d5,d0")
    a("\tlsrl #3,d0")
    a("\taddl d6,a0@(%d,d0:l:4)" % Lo["B_ROOKF"])
    a("\tjra Lmm_list")
    a("Lmm_mk:")
    a("\tcmpl #6,d7")
    a("\tjne Lmm_list")
    a("\tmovel d2,a0@(%d,d4:l:4)" % Lo["B_KING"])
    a("Lmm_list:")                              # squares and lists
    a("\tmovel a0@(%d,d1:l:4),d7" % Lo["B_PIDX"])
    a("\tmovel d5,a1@(0,d2:l:4)")
    a("\tclrl a1@(0,d1:l:4)")
    a("\tmovel d7,a0@(%d,d2:l:4)" % Lo["B_PIDX"])
    a("\tmovel d5,d0")
    a("\tlsrl #3,d0")
    a("\tasll #4,d0")
    a("\taddl d7,d0")
    a("\tmovel d2,a0@(%d,d0:l:4)" % Lo["B_PLIST"])
    # castling rights
    a("\tmovel a0@(%d),d6" % Lo["B_CASTLE"])
    a("\tjeq Lmm_side")
    a("\tlea _castle_mask,a4")
    a("\tmovel d6,d0")
    a("\tandl a4@(0,d1:l:4),d0")
    a("\tandl a4@(0,d2:l:4),d0")
    a("\tcmpl d6,d0")
    a("\tjeq Lmm_side")
    for sym, off in (("_z_castle_lo", K0), ("_z_castle_hi", K1)):
        a("\tlea %s,a4" % sym)
        a("\tmovel a4@(0,d6:l:4),d7")
        a("\teorl d7,a0@(%d)" % off)
        a("\tmovel a4@(0,d0:l:4),d7")
        a("\teorl d7,a0@(%d)" % off)
    a("\tmovel d0,a0@(%d)" % Lo["B_CASTLE"])
    a("Lmm_side:")
    a("\tmoveq #1,d0")
    a("\teorl d0,a0@(%d)" % Lo["B_SIDE"])
    a("\tmovel _z_side_lo,d0")
    a("\teorl d0,a0@(%d)" % K0)
    a("\tmovel _z_side_hi,d0")
    a("\teorl d0,a0@(%d)" % K1)
    a("\ttstl d4")
    a("\tjeq Lmm_white")
    a("\taddql #1,a0@(%d)" % Lo["B_FULLMOVE"])
    a("Lmm_white:")
    a("\taddql #1,a0@(%d)" % Lo["B_PLY"])
    if late:
        a("\tmoveq #%d,d0" % Lo["UNDO_SIZE"])
        a("\taddl d0,a0@(%d)" % Lo["B_UNDO"])
    a("\tmoveml sp@+,%s" % RESTORE)
    a("\trts")
    return "\n".join(L) + "\n"


def unmakemove(late=False):
    """void unmake_move_68k(Board *b): board.c unmake_move_c() for the common moves; late as in makemove()."""
    Lo = LAYOUT
    L = []
    a = L.append
    a("| unmake_move_68k(b): board.c unmake_move_c() for every move but en passant and castling")
    a("| (those jump to the C, the board untouched). Generated by m68k/gen/gen_asm68k.py; do not")
    a("| edit.")
    a("| a0 board, a1 squares, a2 undo record; d1 from, d2 to, d3 m, d4 side, d5 piece.")
    a("\t.text")
    a("\t.align 1")
    a("\t.globl _unmake_move_68k")
    a("_unmake_move_68k:")
    a("\tmovel sp@(4),a0")
    if late:
        a("\tmovel a0@(%d),d0" % Lo["B_UNDO"])
        a("\tlea a0@(-%d,d0:l),a1" % Lo["UNDO_SIZE"])
    else:
        a("\tmovel a0@(%d),d0" % Lo["B_PLY"])
        a("\tsubql #1,d0")
        a("\tmovel d0,d1")
        a("\tasll #6,d0")
        a("\tasll #2,d1")
        a("\tsubl d1,d0")
        a("\tlea a0@(%d,d0:l),a1" % Lo["B_HIST"])
    a("\tmovel a1@,d0")
    a("\tandl #%d,d0" % SPECIAL)
    a("\tjne _unmake_move_c")
    a("\tmoveml %s,sp@-" % SAVE)
    a("\tmovel a1,a2")
    a("\tsubql #1,a0@(%d)" % Lo["B_PLY"])
    if late:
        a("\tmoveq #%d,d0" % Lo["UNDO_SIZE"])
        a("\tsubl d0,a0@(%d)" % Lo["B_UNDO"])
    a("\tlea a0@(%d),a1" % Lo["B_SQ"])
    a("\tmovel a2@,d3")
    a("\tmoveq #127,d1")
    a("\tandl d3,d1")
    a("\tmovel d3,d2")
    a("\tlsrl #7,d2")
    a("\tmoveq #127,d0")
    a("\tandl d0,d2")
    a("\tmoveq #1,d0")
    a("\teorl d0,a0@(%d)" % Lo["B_SIDE"])
    a("\tmovel a0@(%d),d4" % Lo["B_SIDE"])
    a("\tjeq Lum_white")
    a("\tsubql #1,a0@(%d)" % Lo["B_FULLMOVE"])
    a("Lum_white:")
    # a promotion: the new piece on 'to' becomes the pawn again, which then moves back
    a("\tmovel d3,d0")
    a("\tandl #%d,d0" % PROMO)
    a("\tjeq Lum_move")
    a("\tmovel a1@(0,d2:l:4),d5")
    a("\tsubql #1,a0@(%d,d5:l:4)" % Lo["B_COUNT"])
    a("\tmovel d4,d5")
    a("\tasll #3,d5")
    a("\taddql #1,d5")                          # the side's pawn
    a("\taddql #1,a0@(%d,d5:l:4)" % Lo["B_COUNT"])
    a("\tmovel d5,a1@(0,d2:l:4)")
    a("Lum_move:")
    # move_back(to, from)
    a("\tmovel a1@(0,d2:l:4),d5")
    a("\tmovel a0@(%d,d2:l:4),d7" % Lo["B_PIDX"])
    a("\tmovel d5,a1@(0,d1:l:4)")
    a("\tclrl a1@(0,d2:l:4)")
    a("\tmovel d7,a0@(%d,d1:l:4)" % Lo["B_PIDX"])
    a("\tmovel d5,d0")
    a("\tlsrl #3,d0")
    a("\tasll #4,d0")
    a("\taddl d7,d0")
    a("\tmovel d1,a0@(%d,d0:l:4)" % Lo["B_PLIST"])
    a("\tmoveq #7,d0")
    a("\tandl d5,d0")
    a("\tcmpl #6,d0")
    a("\tjne Lum_cap")
    a("\tmovel d1,a0@(%d,d4:l:4)" % Lo["B_KING"])
    a("Lum_cap:")
    # put_back(to, captured, capslot)
    a("\tmovel a2@(4),d5")
    a("\tjeq Lum_state")
    a("\tmovel a2@(8),d7")                      # slot
    a("\tmovel d5,d0")
    a("\tlsrl #3,d0")                           # c
    a("\tmovel a0@(%d,d0:l:4),d6" % Lo["B_PCOUNT"])  # n
    a("\taddql #1,a0@(%d,d0:l:4)" % Lo["B_PCOUNT"])
    a("\taddql #1,a0@(%d,d5:l:4)" % Lo["B_COUNT"])
    a("\tasll #4,d0")                           # c*16
    a("\tcmpl d7,d6")
    a("\tjeq Lum_same")
    a("\tmovel d0,d1")
    a("\taddl d7,d1")                           # c*16 + slot
    a("\tmovel a0@(%d,d1:l:4),d3" % Lo["B_PLIST"])  # moved
    a("\taddl d0,d6")                           # c*16 + n
    a("\tmovel d3,a0@(%d,d6:l:4)" % Lo["B_PLIST"])
    a("\tsubl d0,d6")                           # n
    a("\tmovel d6,a0@(%d,d3:l:4)" % Lo["B_PIDX"])
    a("Lum_same:")
    a("\taddl d7,d0")
    a("\tmovel d2,a0@(%d,d0:l:4)" % Lo["B_PLIST"])
    a("\tmovel d7,a0@(%d,d2:l:4)" % Lo["B_PIDX"])
    a("\tmovel d5,a1@(0,d2:l:4)")
    a("Lum_state:")
    for dst, src in ((Lo["B_PSQ"], 32), (Lo["B_PSQ"] + 4, 36), (Lo["B_PHASE"], 40),
                     (Lo["B_PKEY"], 44), (Lo["B_PKEY"] + 4, 48), (Lo["B_ROOKF"], 52),
                     (Lo["B_ROOKF"] + 4, 56), (Lo["B_CASTLE"], 12), (Lo["B_EP"], 16),
                     (Lo["B_FIFTY"], 20), (Lo["B_KEY"], 24), (Lo["B_KEY"] + 4, 28)):
        if not (late and src in (32, 36)):
            a("\tmovel a2@(%d),a0@(%d)" % (src, dst))
    a("\tmoveml sp@+,%s" % RESTORE)
    a("\trts")
    return "\n".join(L) + "\n"


def qsearch68k(table=False):
    """int qsearch_68k(int alpha, int beta, int ply, int check): search.c qsearch_c(), the
    quiescence, with 68000 instructions for both sets (17 Dec 2026). The same nodes in the same
    order: the node count and poll(), the stop flag, the selective depth, the material draw, the
    ply limit, the check test, the evasions of a side in check (through the C,
    qsearch_evasions, with this routine for the children), the stand pat, then the captures and
    promotions in the order of the C's key (a stable sort there, a stable selection here), delta
    pruning, the exchange test and
    the legality test, each move's child searched by this routine itself.
    Register convention of the routine with itself: alpha in d0, beta in d1, ply in a0, check in
    a1, the score back in d0; no C frame. Everything else it reaches through search.c's QsEnv
    (qs_env), as the build resolves it, with the C calling convention.

    With table=True (22 Dec 2026) it is qsearch_tt_68k: the same routine with the transposition
    table, SearchOptions.qs_tt. tt.c tt_probe() and tt_store_q() are written out in it on the
    entry's fields (TT): a probe before the stand pat, whose bound can answer, give the static
    evaluation and sharpen the stand pat; the table's move first among the captures, by a key
    below all others, and exempt from delta pruning and the exchange test; and the store at the
    end of a node that searched its captures. The board stays in a4, the bucket in the frame."""
    Lo = LAYOUT
    MOVES, KEYS = 0, 4 * 256
    QN, QLEFT, QSTAND = KEYS + 2 * 256, KEYS + 2 * 256 + 4, KEYS + 2 * 256 + 8
    QALPHA0, QSEV, QMOVE, QBUCKET = (QSTAND + 4 * k for k in (1, 2, 3, 4))    # table only
    FRAME = QBUCKET + 4 if table else QSTAND + 4
    NAME = "_qsearch_tt_68k" if table else "_qsearch_68k"
    L = []
    a = L.append

    def call(slot, *args):
        """the QsEnv function in slot with the arguments (pushed last to first)"""
        for x in reversed(args):
            a("\tmovel %s,sp@-" % x if not x.startswith("#") else "\tpea %s:w" % x[1:])
        a("\tmovel a5@(%d),a0" % QS[slot])
        a("\tjsr a0@")
        if args:
            a("\taddql #%d,sp" % (4 * len(args)) if 4 * len(args) <= 8 else "\tlea sp@(%d),sp" % (4 * len(args)))

    def evaluate():
        """d0 = evaluate(B): the 68000's register entry (docs/ABI.md; it changes d0-d3 and
        a0-a2 only), the 68020-040 set's routine through qs_env"""
        if T68000:
            a("\tjbsr _evaluate_68k_r")
        else:
            call("evaluate", "a4")

    def victim_kind(m, dst, tag):
        """dst = the kind of the piece m captures: a pawn for en passant, else the kind on 'to'.
        The 68000 form (17 Dec 2026) takes 'to' x 4 by word operations and the cell's low byte."""
        a("\tbtst #18,%s" % m)
        a("\tjeq Lqs_%s_sq" % tag)
        a("\tmoveq #1,%s" % dst)
        a("\tjra Lqs_%s_k" % tag)
        a("Lqs_%s_sq:" % tag)
        if T68000:
            a("\tmovel %s,%s" % (m, dst))
            a("\tandl #0x3f80,%s" % dst)
            a("\tlsrw #5,%s" % dst)
            a("\tmoveb a3@(3,%s:l),%s" % (dst, dst))
            a("\tandw #7,%s" % dst)
        else:
            a("\tmovel %s,%s" % (m, dst))
            a("\tlsrl #5,%s" % dst)
            a("\tandl #0x1fc,%s" % dst)
            a("\tmovel a3@(0,%s:l),%s" % (dst, dst))
            a("\tandl #7,%s" % dst)
        a("Lqs_%s_k:" % tag)

    def from_kind(m, dst):
        """dst = the kind of the piece on m's 'from' square (m and dst may be one register).
        The 68000 form reads the cell's low byte and masks it as a word; its upper word is 0."""
        if m == dst:
            a("\tandl #127,%s" % dst)
        else:
            a("\tmoveq #127,%s" % dst)
            a(("\tandw %s,%s" if T68000 else "\tandl %s,%s") % (m, dst))
        a("\taddw %s,%s" % (dst, dst))
        a("\taddw %s,%s" % (dst, dst))
        if T68000:
            a("\tmoveb a3@(3,%s:l),%s" % (dst, dst))
            a("\tandw #7,%s" % dst)
        else:
            a("\tmovel a3@(0,%s:l),%s" % (dst, dst))
            a("\tandl #7,%s" % dst)

    a("| %s(alpha, beta, ply, check): search.c qsearch_c()%s, the same tree. Generated by"
      % (NAME[1:], " with the table (qs_tt)" if table else ""))
    a("| m68k/gen/gen_asm68k.py; do not edit.")
    a("| d4 alpha, d5 beta, d6 ply, d7 best (check at first); a3 squares, a4 the board, a5 qs_env,")
    a("| a6 the move being tried; the frame holds the moves (sp@(%d)), their order keys as words" % MOVES)
    a("| (sp@(%d)), their count, the count left and the stand pat. The capture generator, make and" % KEYS)
    a("| unmake are called by their register entries on the 68000 (docs/ABI.md), the rest by the C")
    a("| convention.")
    a("\t.text")
    a("\t.align 1")
    a("\t.globl %s" % NAME)
    a(NAME + ":")
    if T68000:
        # The C entry keeps d2, d3 and a2 for the C caller: the routines the quiescence calls
        # by register may change them, and the recursion (Lqs) does not save them.
        a("\tmoveml #0x3020,sp@-")
        a("\tmovel sp@(16),d0")
        a("\tmovel sp@(20),d1")
        a("\tmovel sp@(24),a0")
        a("\tmovel sp@(28),a1")
        a("\tjbsr Lqs")
        a("\tmoveml sp@+,#0x040c")
        a("\trts")
    else:
        a("\tmovel sp@(4),d0")
        a("\tmovel sp@(8),d1")
        a("\tmovel sp@(12),a0")
        a("\tmovel sp@(16),a1")
    a("Lqs:")
    a("\tmoveml %s,sp@-" % SAVE)
    a("\tlea sp@(%d),sp" % -FRAME)
    a("\tmovel d0,d4")
    a("\tmovel d1,d5")
    a("\tmovel a0,d6")
    a("\tmovel a1,d7")
    a("\tlea _qs_env,a5")
    a("\tmovel a5@,a0")
    a("\tmovel a0@,a4")                          # B
    a("\tlea a4@(%d),a3" % Lo["B_SQ"])
    # nodes++; poll() where the count's low bits under the build's mask are zero (WILLI_POLL - 1,
    # the main search's interval: a fixed 1,024 here once left the 68000 up to 4 s past its time)
    a("\tmovel a5@(%d),a0" % QS["nodes_lo"])
    a("\taddql #1,a0@")
    a("\tjcc Lqs_nc")
    a("\tmovel a5@(%d),d0" % QS["nodes_hi"])
    a("\tjeq Lqs_nc")
    a("\tmovel d0,a1")
    a("\taddql #1,a1@")
    a("Lqs_nc:")
    a("\tmovel a0@,d0")
    a("\tandl a5@(%d),d0" % QS["poll_mask"])
    a("\tjne Lqs_np")
    call("poll")
    a("Lqs_np:")
    a("\tmovel a5@(%d),a0" % QS["stop"])
    a("\ttstl a0@")
    a("\tjne Lqs_ret0")
    a("\tmovel a5@(%d),a0" % QS["seldepth"])
    a("\tcmpl a0@,d6")
    a("\tjle Lqs_sd")
    a("\tmovel d6,a0@")
    a("Lqs_sd:")
    # INSUFFICIENT_MATERIAL: four pieces or fewer, then the C test
    a("\tmovel a4@(%d),d0" % Lo["B_PCOUNT"])
    a("\taddl a4@(%d),d0" % (Lo["B_PCOUNT"] + 4))
    a("\tmoveq #4,d1")
    a("\tcmpl d1,d0")
    a("\tjgt Lqs_mat")
    call("insufficient", "a4")
    a("\ttstl d0")
    a("\tjne Lqs_ret0")
    a("Lqs_mat:")
    a("\tmoveq #126,d0")                          # MAX_PLY - 2
    a("\tcmpl d0,d6")
    a("\tjlt Lqs_ply")
    evaluate()
    a("\tjra Lqs_out")
    a("Lqs_ply:")
    a("\ttstl d7")
    a("\tjpl Lqs_ck")
    call("in_check", "a4")
    a("\tmovel d0,d7")
    a("Lqs_ck:")
    a("\ttstl d7")
    a("\tjeq Lqs_quiet")
    call("evasions_tt" if table else "evasions", "d4", "d5", "d6")
    a("\tjra Lqs_out")
    a("Lqs_quiet:")
    if table:
        a("\tmovel d4,sp@(%d)" % QALPHA0)
        a("\tmovel a4@(%d),d0" % Lo["B_KEY"])     # the bucket: two entries of 16 bytes
        a("\tandl _tt_mask,d0")
        a("\tasll #5,d0")
        a("\tmoveal _tt_table,a0")
        a("\taddal d0,a0")
        a("\tmovel a0,sp@(%d)" % QBUCKET)
        a("\tmovel a4@(%d),d0" % (Lo["B_KEY"] + 4))
        a("\tcmpl a0@,d0")
        a("\tjne Lqs_p1")
        a("\ttstb a0@(%d)" % TT["bound"])
        a("\tjne Lqs_hit")
        a("Lqs_p1:")
        a("\tlea a0@(16),a0")
        a("\tcmpl a0@,d0")
        a("\tjne Lqs_miss")
        a("\ttstb a0@(%d)" % TT["bound"])
        a("\tjne Lqs_hit")
        a("Lqs_miss:")
        a("\tclrl sp@(%d)" % QMOVE)
    evaluate()                                      # stand pat
    if table:
        a("\tmovel d0,sp@(%d)" % QSEV)
        a("Lqs_stand:")
    a("\tcmpl d5,d0")
    a("\tjge Lqs_out")
    a("\tcmpl d4,d0")
    a("\tjle Lqs_al")
    a("\tmovel d0,d4")
    a("Lqs_al:")
    a("\tmovel d0,sp@(%d)" % QSTAND)
    a("\tcmpl _search_stack_low,sp")                  # no room for another frame: the stand pat (c/search.c, search_stack_low)
    a("\tjcs Lqs_out")
    a("\tmovel d0,d7")                            # best = stand
    # the routines called by register (docs/ABI.md) may change d0-d3 and a0-a2: what the loop
    # keeps across them is in d4-d7, a5, a6 and the frame
    if T68000:
        a("\tlea sp@(%d),a0" % MOVES)
        a("\tjbsr _gen_captures_68k_r")
    else:                                        # the 68020-040 set has no register entries
        a("\tpea sp@(%d)" % MOVES)
        a("\tmovel a4,sp@-")
        a("\tmovel a5@(%d),a0" % QS["gen_captures"])
        a("\tjsr a0@")
        a("\taddql #8,sp")
    a("\tmovel d0,d2")
    # The order key, sorted in by stable insertion: a promotion 8 (a capturing one 8 - the
    # victim's kind), else 16 * the victim's rank (queen 1 .. pawn 5) + the attacker's kind.
    if T68000:
        # The 68000 form (17 Dec 2026): the moves and keys by pointers, the attacker's kind
        # first and the victim's after it, each from its cell's low byte with word operations;
        # the key is the attacker's kind + 80 - 16 x (the victim's kind - 1), the same number.
        a("\tmovel d2,d3")
        a("\tsubql #1,d3")
        a("\tjmi Lqs_sorted")
        a("\tlea sp@(%d),a1" % KEYS)
        a("\tlea sp@(%d),a6" % MOVES)
        a("Lqs_sort:")
        a("\tmovel a6@+,d1")                         # m
        a("\tmovel d1,d0")
        a("\tandl #%d,d0" % PROMO)
        a("\tjne Lqs_k_pr")
        from_kind("d1", "d0")                        # the attacker
        a("\tbtst #18,d1")
        a("\tjne Lqs_k_ep")
        a("\tandl #0x3f80,d1")
        a("\tlsrw #5,d1")
        a("\tmoveb a3@(3,d1:l),d1")
        a("\tandw #7,d1")                            # the victim
        a("Lqs_k_v:")
        a("\tsubql #1,d1")
        a("\tcmpw #4,d1")
        a("\tjhi Lqs_k_done")                         # not a kind 1..5: rank 0
        a("\tlslw #4,d1")
        a("\tsubw d1,d0")
        a("\taddl #80,d0")
        a("Lqs_k_done:")
        a("\tmovew d0,a1@+")
        a("\tdbra d3,Lqs_sort")
        a("\tjra Lqs_sorted")
        a("Lqs_k_ep:")
        a("\tmoveq #1,d1")
        a("\tjra Lqs_k_v")
        a("Lqs_k_pr:")                                # a promotion: 8, or 8 - the victim's kind
        a("\tmoveq #8,d0")
        a("\tbtst #17,d1")
        a("\tjeq Lqs_k_done")
        a("\tandl #0x3f80,d1")
        a("\tlsrw #5,d1")
        a("\tmoveb a3@(3,d1:l),d1")
        a("\tandw #7,d1")
        a("\tsubw d1,d0")
        a("\tjra Lqs_k_done")
    else:
        a("\tmoveq #0,d3")
        a("Lqs_sort:")
        a("\tcmpl d2,d3")
        a("\tjge Lqs_sorted")
        a("\tmovel d3,d0")
        a("\taddl d0,d0")
        a("\tlea sp@(%d,d0:l),a1" % KEYS)            # &keys[i]
        a("\taddl d0,d0")
        a("\tlea sp@(%d,d0:l),a6" % MOVES)           # &moves[i]
        a("\tmovel a6@,d1")                           # m
        a("\tmovel d1,d0")
        a("\tandl #%d,d0" % PROMO)
        a("\tjeq Lqs_k_np")
        a("\tmoveq #8,d0")
        a("\tbtst #17,d1")
        a("\tjeq Lqs_k_done")
        a("\tmovel d1,a0")                            # the promotion's victim
        a("\tmovel d1,d1")
        a("\tlsrl #5,d1")
        a("\tandl #0x1fc,d1")
        a("\tmovel a3@(0,d1:l),d1")
        a("\tandw #7,d1")
        a("\tsubw d1,d0")
        a("\tmovel a0,d1")
        a("\tjra Lqs_k_done")
        a("Lqs_k_np:")
        a("\tmovel d1,a0")
        victim_kind("d1", "d0", "kv")
        a("\tsubql #1,d0")                            # rank: 6 - kind for kinds 1..5, else 0
        a("\tmoveq #4,d1")
        a("\tcmpl d1,d0")
        a("\tjhi Lqs_k_r0")
        a("\tsubw d0,d1")
        a("\taddqw #1,d1")
        a("\tmovel d1,d0")
        a("\tjra Lqs_k_r")
        a("Lqs_k_r0:")
        a("\tmoveq #0,d0")
        a("Lqs_k_r:")
        a("\tlslw #4,d0")
        a("\tmovel a0,d1")
        from_kind("d1", "d1")
        a("\taddw d1,d0")
        a("\tmovel a0,d1")
        a("Lqs_k_done:")
        a("\tmovew d0,a1@")
        a("\taddql #1,d3")
        a("\tjra Lqs_sort")
    a("Lqs_sorted:")
    if table:
        # the table's move, when it is among the captures, gets the smallest key; the frame's
        # slot then holds the best move found, none yet
        a("\tmovel sp@(%d),d1" % QMOVE)
        a("\tjeq Lqs_nott")
        a("\tclrl sp@(%d)" % QMOVE)
        a("\tmovel d2,d3")
        a("\tsubql #1,d3")
        a("\tjmi Lqs_nott")
        a("\tlea sp@(%d),a0" % MOVES)
        a("\tlea sp@(%d),a1" % KEYS)
        a("Lqs_ttl:")
        a("\tcmpl a0@+,d1")
        a("\tjeq Lqs_ttf")
        a("\taddql #2,a1")
        a("\tdbra d3,Lqs_ttl")
        a("\tjra Lqs_nott")
        a("Lqs_ttf:")
        a("\tmovew #-1,a1@")
        a("Lqs_nott:")
    # The moves in the C's order, chosen one at a time: the first move with the smallest key
    # not yet taken, which is the order of the C's stable sort; a node that cuts off or prunes
    # after a few moves never orders the rest. A taken key becomes 0x7fff.
    a("\tmovel d2,sp@(%d)" % QN)
    a("\tmovel d2,sp@(%d)" % QLEFT)
    a("Lqs_loop:")
    a("\tsubql #1,sp@(%d)" % QLEFT)
    a("\tjmi Lqs_best")
    a("\tlea sp@(%d),a1" % KEYS)
    if T68000:                                   # counted by DBRA on the 68000
        a("\tmovel sp@(%d),d3" % QN)
        a("\tsubql #1,d3")
    else:
        a("\tmovel sp@(%d),d0" % QN)
        a("\taddl d0,d0")
        a("\tlea a1@(0,d0:l),a6")                # the end of the keys
    a("\tmovew #0x7fff,d0")
    a("\tmovel a1,a0")
    a("Lqs_scan:")
    a("\tmovew a1@+,d1")
    a("\tcmpw d0,d1")
    a("\tjge Lqs_sn")
    a("\tmovew d1,d0")
    a("\tlea a1@(-2),a0")
    a("Lqs_sn:")
    if T68000:
        a("\tdbra d3,Lqs_scan")
    else:
        a("\tcmpl a6,a1")
        a("\tjcs Lqs_scan")
    a("\tmovew #0x7fff,a0@")
    a("\tmovel a0,d1")
    a("\tsubl sp,d1")
    a("\tsubl #%d,d1" % KEYS)                    # 2 * index
    a("\taddl d1,d1")
    a("\tmovel sp@(%d,d1:l),d1" % MOVES)
    a("\tmovel d1,a6")                            # m, kept across the calls
    if table:
        a("\ttstw d0")                              # the table's move: no pruning
        a("\tjmi Lqs_legal")
    a("\tmovel d1,d0")
    a("\tandl #%d,d0" % PROMO)
    a("\tjne Lqs_legal")
    victim_kind("d1", "d0", "lv")
    a("\taddw d0,d0")
    a("\taddw d0,d0")
    a("\tlea _piece_value,a0")
    a("\tmovel a0@(0,d0:l),d0")                  # the victim's value
    a("\tmovel a5@(%d),a0" % QS["opt_delta"])
    a("\ttstl a0@")
    a("\tjeq Lqs_nodelta")
    a("\tmovel sp@(%d),d1" % QSTAND)              # delta: stand + value + 200 <= alpha
    a("\taddl d0,d1")
    a("\taddl #200,d1")
    a("\tcmpl d4,d1")
    a("\tjle Lqs_best")
    a("Lqs_nodelta:")
    a("\tmovel a5@(%d),a0" % QS["opt_see_qs"])
    a("\ttstl a0@")
    a("\tjeq Lqs_legal")
    a("\tmovel a6,d1")                       # a more valuable attacker: the exchange test
    from_kind("d1", "d1")
    a("\taddw d1,d1")
    a("\taddw d1,d1")
    a("\tlea _piece_value,a0")
    a("\tmovel a0@(0,d1:l),d1")
    a("\tcmpl d0,d1")
    a("\tjle Lqs_legal")
    a("\tclrl sp@-")
    a("\tmovel a6,sp@-")
    a("\tmovel a4,sp@-")
    a("\tmovel a5@(%d),a0" % QS["see_ge"])
    a("\tjsr a0@")
    a("\tlea sp@(12),sp")
    a("\ttstl d0")
    a("\tjeq Lqs_loop")
    a("Lqs_legal:")
    if T68000:                                   # the legality test by its register entry
        a("\tmovel a6,d0")
        a("\tjbsr _legal_not_in_check_68k_r")
        a("\ttstl d0")
        a("\tjeq Lqs_loop")
    else:
        a("\tmovel a6,sp@-")
        a("\tmovel a4,sp@-")
        a("\tmovel a5@(%d),a0" % QS["legal"])
        a("\tjsr a0@")
        a("\ttstl d0")
        a("\tjeq Lqs_skip")
    if T68000:                                   # gives_check by its register entry
        a("\tmovel a6,d0")
        a("\tjbsr _gives_check_68k_r")
    else:
        a("\tmovel a5@(%d),a0" % QS["gives_check"])   # the same two arguments
        a("\tjsr a0@")
        a("\taddql #8,sp")
    a("\tmovel d0,sp@-")                          # the child's check flag
    if T68000:
        a("\tmovel a6,d0")
        a("\tjbsr _make_move_68k_r")
    else:
        a("\tmovel a6,sp@-")
        a("\tmovel a4,sp@-")
        a("\tmovel a5@(%d),a0" % QS["make"])
        a("\tjsr a0@")
        a("\taddql #8,sp")
    a("\tmovel sp@+,a1")
    a("\tmovel d6,a0")                            # the child: -beta, -alpha, ply + 1
    a("\taddql #1,a0")
    a("\tmovel d5,d0")
    a("\tnegl d0")
    a("\tmovel d4,d1")
    a("\tnegl d1")
    a("\tjbsr Lqs")
    a("\tnegl d0")
    a("\tmovel d0,sp@-")
    if T68000:
        a("\tjbsr _unmake_move_68k_r")
    else:
        a("\tmovel a4,sp@-")
        a("\tmovel a5@(%d),a0" % QS["unmake"])
        a("\tjsr a0@")
        a("\taddql #4,sp")
    a("\tmovel sp@+,d0")
    a("\tmovel a5@(%d),a0" % QS["stop"])
    a("\ttstl a0@")
    a("\tjne Lqs_ret0")
    a("\tcmpl d7,d0")                             # v > best: best = v; v > alpha: alpha = v;
    a("\tjle Lqs_loop")                           # v >= beta: return best
    a("\tmovel d0,d7")
    a("\tcmpl d4,d0")
    a("\tjle Lqs_loop")
    a("\tmovel d0,d4")
    if table:
        a("\tmovel a6,sp@(%d)" % QMOVE)
    a("\tcmpl d5,d0")
    a("\tjge Lqs_best")
    a("\tjra Lqs_loop")
    a("Lqs_skip:")
    a("\taddql #8,sp")
    a("\tjra Lqs_loop")
    a("Lqs_best:")
    if table:                                       # tt.c tt_store_q()
        a("\tmovel sp@(%d),a0" % QBUCKET)
        a("\tmoveq #2,d1")                          # the bound: TT_LOWER, TT_EXACT or TT_UPPER
        a("\tcmpl d5,d7")
        a("\tjge Lqs_sb")
        a("\tmoveq #3,d1")
        a("\tcmpl sp@(%d),d7" % QALPHA0)
        a("\tjgt Lqs_sb")
        a("\tmoveq #1,d1")
        a("Lqs_sb:")
        a("\tmovel a4@(%d),d0" % (Lo["B_KEY"] + 4))
        a("\tcmpl a0@,d0")
        a("\tjne Lqs_s1")
        a("\ttstb a0@(%d)" % TT["bound"])
        a("\tjne Lqs_same")
        a("Lqs_s1:")
        a("\tlea a0@(16),a1")
        a("\tcmpl a1@,d0")
        a("\tjne Lqs_s2")
        a("\ttstb a1@(%d)" % TT["bound"])
        a("\tjeq Lqs_s2")
        a("\tmovel a1,a0")
        a("Lqs_same:")                               # this position: not over a deeper result of this search
        a("\ttstb a0@(%d)" % TT["depth"])
        a("\tjeq Lqs_keep")
        a("\tmoveb a0@(%d),d2" % TT["age"])
        a("\tcmpb _tt_age+3,d2")
        a("\tjeq Lqs_stored")
        a("Lqs_keep:")
        a("\tmovel sp@(%d),d2" % QMOVE)
        a("\tjne Lqs_put")
        a("\tmovel a0@(%d),d2" % TT["move"])       # none found: the known move stays
        a("\tjra Lqs_put")
        a("Lqs_s2:")                                 # another: the first slot if empty or old
        a("\ttstb a0@(%d)" % TT["bound"])
        a("\tjeq Lqs_new")
        a("\tmoveb a0@(%d),d2" % TT["age"])
        a("\tcmpb _tt_age+3,d2")
        a("\tjne Lqs_new")
        a("\tmovel a1,a0")
        a("Lqs_new:")
        a("\tmovel sp@(%d),d2" % QMOVE)
        a("Lqs_put:")
        a("\tmovel d0,a0@+")
        a("\tmovel d2,a0@+")
        a("\tmovel d7,d0")                          # a mate score counts from this node
        a("\tcmpw #%d,d0" % MATE_BOUND)
        a("\tjlt Lqs_m1")
        a("\taddl d6,d0")
        a("\tjra Lqs_m2")
        a("Lqs_m1:")
        a("\tcmpw #%d,d0" % -MATE_BOUND)
        a("\tjgt Lqs_m2")
        a("\tsubl d6,d0")
        a("Lqs_m2:")
        a("\tmovew d0,a0@+")
        a("\tmovew sp@(%d),a0@+" % (QSEV + 2))
        a("\tmovew d1,a0@+")                        # depth 0 and the bound
        a("\tmoveb _tt_age+3,a0@")
        a("Lqs_stored:")
    a("\tmovel d7,d0")
    a("\tjra Lqs_out")
    a("Lqs_ret0:")
    a("\tmoveq #0,d0")
    a("Lqs_out:")
    a("\tlea sp@(%d),sp" % FRAME)
    a("\tmoveml sp@+,%s" % RESTORE)
    a("\trts")
    if table:                                       # tt.c tt_probe() found the position at a0
        a("Lqs_hit:")
        a("\tmovel a0@(%d),sp@(%d)" % (TT["move"], QMOVE))
        a("\tmovew a0@(%d),d0" % TT["score"])
        a("\textl d0")
        a("\tcmpw #%d,d0" % MATE_BOUND)
        a("\tjlt Lqs_h1")
        a("\tsubl d6,d0")
        a("\tjra Lqs_h2")
        a("Lqs_h1:")
        a("\tcmpw #%d,d0" % -MATE_BOUND)
        a("\tjgt Lqs_h2")
        a("\taddl d6,d0")
        a("Lqs_h2:")
        a("\tmoveb a0@(%d),d2" % TT["bound"])
        a("\tmovew a0@(%d),d1" % TT["eval"])
        a("\textl d1")
        a("\tmovel d1,sp@(%d)" % QSEV)
        a("\tsubqb #2,d2")
        a("\tjgt Lqs_out")                          # TT_EXACT
        a("\tjeq Lqs_hlow")
        a("\tcmpl d4,d0")                           # TT_UPPER
        a("\tjle Lqs_out")
        a("\tcmpl d1,d0")
        a("\tjlt Lqs_stand")
        a("\tmovel d1,d0")
        a("\tjra Lqs_stand")
        a("Lqs_hlow:")
        a("\tcmpl d5,d0")
        a("\tjge Lqs_out")
        a("\tcmpl d1,d0")
        a("\tjgt Lqs_stand")
        a("\tmovel d1,d0")
        a("\tjra Lqs_stand")
    return "\n".join(L) + "\n"


STATE = "#0x7af7"   # MOVEM: d0-d2, d4-d7, a1, a3-a6, twelve registers (not a0, a2, d3)


def qsearchtt68k():
    """The quiescence with the transposition table: see qsearch68k()."""
    return qsearch68k(table=True)


def makemove000():
    """void make_move_68k(Board *b, u32 m) for the 68000 and 68010, written for them (17 Dec
    2026) rather than translated from the 68020-040 routine: board.c make_move_c() for every move
    but en passant and castling. What the translation paid for, it avoids:
      - square numbers are held scaled once (from*4 in d1, to*4 in d2), so the int arrays of the
        squares and of pidx are indexed with no shift, through their own base registers;
      - the piece-square record of piece p on square s, at p*2048 + s*16, takes ROR.W #5 of p
        (p < 16) and two word additions instead of a shift by 11 (30 clocks) and one by 4;
      - the board pointer is based at b + 1600, which brings count[], rook_files[] and the
        history within the 68000's 8-bit index displacement;
      - the key's changes by the mover and the side to move's are combined in a register
        before they reach memory.
    The 68000 has only long or word index registers: every index here is a long whose upper
    word is zero, computed from small values with word arithmetic."""
    Lo = LAYOUT
    R = 1600                                    # a0 = b + R
    K0, K1 = Lo["B_KEY"] - R, Lo["B_KEY"] + 4 - R
    PSQ, PH, CNT = Lo["B_PSQ"] - R, Lo["B_PHASE"] - R, Lo["B_COUNT"] - R
    PK, RF = Lo["B_PKEY"] - R, Lo["B_ROOKF"] - R
    L = []
    a = L.append

    def rec(piece, sq4, areg, tmp="d0", tmp2="d6"):
        """areg = &piece_sq[piece][sq] (a3 = piece_sq): (piece ror 5) + sq4*4, a word sum."""
        a("\tmovel %s,%s" % (piece, tmp))
        a("\trorw #5,%s" % tmp)
        a("\tmovel %s,%s" % (sq4, tmp2))
        a("\taddw %s,%s" % (tmp2, tmp2))
        a("\taddw %s,%s" % (tmp2, tmp2))
        a("\taddw %s,%s" % (tmp2, tmp))
        a("\tlea a3@(0,%s:l),%s" % (tmp, areg))

    def colour4(piece, dst):
        """dst = colour(piece) * 4 = (piece & 8) >> 1."""
        a("\tmoveq #8,%s" % dst)
        a("\tandl %s,%s" % (piece, dst))
        a("\tlsrw #1,%s" % dst)

    def rook_bit(sq4, dst, tmp):
        """dst = 1 << 4*file: file*4 = sq4 & 0x1c."""
        a("\tmoveq #28,%s" % tmp)
        a("\tandl %s,%s" % (sq4, tmp))
        a("\tmoveq #1,%s" % dst)
        a("\tasll %s,%s" % (tmp, dst))

    a("| make_move_68k(b, m) for the 68000: board.c make_move_c() for every move but en passant")
    a("| and castling (those jump to the C). Generated by m68k/gen/gen_asm68k.py; do not edit.")
    a("| a0 board + %d, a1 squares, a2 undo record, a3 piece_sq, a4 a5 records, a6 pidx;" % R)
    a("| d1 from*4, d2 to*4, d3 m, d4 side to move, d5 piece, d7 slot.")
    a("\t.text")
    a("\t.align 1")
    a("\t.globl _make_move_68k")
    a("_make_move_68k:")
    a("\tmovel sp@(8),d0")
    a("\tandl #%d,d0" % SPECIAL)
    a("\tjne _make_move_c")
    a("\tmoveml %s,sp@-" % SAVE)
    a("\tmovel sp@(%d),a0" % (4 + 4 * NSAVE))
    a("\tmovel sp@(%d),d3" % (8 + 4 * NSAVE))
    a("\tmovel a0@(%d),d0" % Lo["B_PLY"])       # u = &hist[ply]
    a("\tmuluw #%d,d0" % Lo["UNDO_SIZE"])
    a("\tlea a0@(%d),a2" % Lo["B_HIST"])
    a("\taddl d0,a2")
    a("\tmovel d3,a2@")
    a("\tclrl a2@(4)")
    # the board's state, twelve words from castle to rook_files, into the record by one MOVEM
    # each way (12 + 8n and 8 + 8n clocks: 212 for twelve words, against 336 one by one)
    a("\tmoveml a0@(%d),%s" % (Lo["B_CASTLE"], STATE))
    a("\tmoveml %s,a2@(12)" % STATE)
    a("\tlea a0@(%d),a1" % Lo["B_SQ"])
    a("\tlea a0@(%d),a6" % Lo["B_PIDX"])
    a("\tlea a0@(%d),a0" % R)
    a("\tlea _piece_sq,a3")
    a("\tmoveq #127,d1")
    a("\tandl d3,d1")
    a("\taddw d1,d1")
    a("\taddw d1,d1")                           # from*4
    a("\tmovel d3,d2")
    a("\tlsrl #5,d2")
    a("\tandl #0x1fc,d2")                       # to*4
    a("\tmovel a0@(%d),d4" % (Lo["B_SIDE"] - R))
    # the en passant square of the position before: out of the key
    a("\tmovel a0@(%d),d0" % (Lo["B_EP"] - R))
    a("\tcmpl #127,d0")
    a("\tjeq Lmm_noep")
    a("\tmoveq #7,d6")
    a("\tandl d6,d0")
    a("\taddw d0,d0")
    a("\taddw d0,d0")
    a("\tlea _z_ep_lo,a4")
    a("\tmovel a4@(0,d0:l),d6")
    a("\teorl d6,a0@(%d)" % K0)
    a("\tlea _z_ep_hi,a4")
    a("\tmovel a4@(0,d0:l),d6")
    a("\teorl d6,a0@(%d)" % K1)
    a("\tmoveq #127,d6")
    a("\tmovel d6,a0@(%d)" % (Lo["B_EP"] - R))
    a("Lmm_noep:")
    a("\taddql #1,a0@(%d)" % (Lo["B_FIFTY"] - R))
    # a capture: the victim out of the key, the sums and its list (remove_piece)
    a("\tbtst #17,d3")
    a("\tjeq Lmm_nocap")
    a("\tmovel a1@(0,d2:l),d5")
    a("\tmovel d5,a2@(4)")
    a("\tmovel a6@(0,d2:l),d7")                 # its slot
    a("\tmovel d7,a2@(8)")
    rec("d5", "d2", "a4")
    a("\tmovel a4@,d6")
    a("\teorl d6,a0@(%d)" % K0)
    a("\tmovel a4@(4),d6")
    a("\teorl d6,a0@(%d)" % K1)
    a("\tmovel a4@(8),d6")
    a("\tsubl d6,a0@(%d)" % PSQ)
    a("\tmovel a4@(12),d6")
    a("\tsubl d6,a0@(%d)" % (PSQ + 4))
    a("\tmovel d5,d0")
    a("\taddw d0,d0")
    a("\taddw d0,d0")                           # victim*4
    a("\tlea _phase_weight_of,a5")
    a("\tmovel a5@(0,d0:l),d6")
    a("\tsubl d6,a0@(%d)" % PH)
    a("\tsubql #1,a0@(%d,d0:l)" % CNT)
    a("\tmoveq #7,d6")
    a("\tandl d5,d6")
    a("\tcmpw #1,d6")
    a("\tjne Lmm_cr")
    a("\tmovel a4@,d6")
    a("\teorl d6,a0@(%d)" % PK)
    a("\tmovel a4@(4),d6")
    a("\teorl d6,a0@(%d)" % (PK + 4))
    a("\tjra Lmm_cl")
    a("Lmm_cr:")
    a("\tcmpw #4,d6")
    a("\tjne Lmm_cl")
    rook_bit("d2", "d6", "d0")                  # rook_files[c] -= 1 << 4*file(to)
    colour4("d5", "d0")
    a("\tsubl d6,a0@(%d,d0:l)" % RF)
    a("Lmm_cl:")
    # the last of the victim's list into its slot: pcount[c]--, plist[c][slot] = plist[c][n]
    colour4("d5", "d0")
    a("\tlea a6@(%d),a5" % (Lo["B_PCOUNT"] - Lo["B_PIDX"]))
    a("\tsubql #1,a5@(0,d0:l)")
    a("\tmovel a5@(0,d0:l),d6")                 # n
    a("\taddw d0,d0")
    a("\taddw d0,d0")
    a("\taddw d0,d0")
    a("\taddw d0,d0")                           # c*64
    a("\taddw d6,d6")
    a("\taddw d6,d6")
    a("\taddw d0,d6")                           # c*64 + n*4
    PL_PC = Lo["B_PLIST"] - Lo["B_PCOUNT"]       # -128
    a("\tmovel a5@(%d,d6:l),d6" % PL_PC)        # the last square
    a("\tmovel d7,d5")
    a("\taddw d5,d5")
    a("\taddw d5,d5")
    a("\taddw d0,d5")                           # c*64 + slot*4
    a("\tmovel d6,a5@(%d,d5:l)" % PL_PC)
    a("\taddw d6,d6")
    a("\taddw d6,d6")
    a("\tmovel d7,a6@(0,d6:l)")                 # pidx[last] = slot
    a("\tclrl a1@(0,d2:l)")
    a("\tclrl a0@(%d)" % (Lo["B_FIFTY"] - R))
    a("Lmm_nocap:")
    # the mover: key (its two changes and the side to move's, combined in one register), sums,
    # pawn key or rook files
    a("\tmovel a1@(0,d1:l),d5")
    rec("d5", "d1", "a4")
    rec("d5", "d2", "a5")
    for off, dst, side in ((0, K0, "_z_side_lo"), (4, K1, "_z_side_hi")):
        a("\tmovel a4@(%d),d6" % off)
        a("\tmovel a5@(%d),d0" % off)
        a("\teorl d0,d6")
        a("\tmovel %s,d0" % side)
        a("\teorl d0,d6")
        a("\teorl d6,a0@(%d)" % dst)
    for off, dst in ((8, PSQ), (12, PSQ + 4)):
        a("\tmovel a5@(%d),d6" % off)
        a("\tsubl a4@(%d),d6" % off)
        a("\taddl d6,a0@(%d)" % dst)
    a("\tmoveq #7,d7")
    a("\tandl d5,d7")
    a("\tcmpw #1,d7")
    a("\tjne Lmm_mr")
    for off in (0, 4):
        a("\tmovel a4@(%d),d6" % off)
        a("\tmovel a5@(%d),d0" % off)
        a("\teorl d0,d6")
        a("\teorl d6,a0@(%d)" % (PK + off))
    a("\tclrl a0@(%d)" % (Lo["B_FIFTY"] - R))
    # a promotion: the pawn that arrived (a5) leaves again, the new piece q takes its square
    a("\tmovel d3,d0")
    a("\tandl #%d,d0" % PROMO)
    a("\tjeq Lmm_nopromo")
    a("\tmoveq #14,d6")
    a("\tlsrl d6,d0")
    a("\tmoveq #8,d7")
    a("\tandl d5,d7")
    a("\torl d0,d7")                            # q
    rec("d7", "d2", "a4")
    for off, dst in ((0, K0), (4, K1)):
        a("\tmovel a5@(%d),d6" % off)
        a("\tmovel a4@(%d),d0" % off)
        a("\teorl d0,d6")
        a("\teorl d6,a0@(%d)" % dst)
        a("\tmovel a5@(%d),d6" % off)
        a("\teorl d6,a0@(%d)" % (PK + off))
    for off, dst in ((8, PSQ), (12, PSQ + 4)):
        a("\tmovel a4@(%d),d6" % off)
        a("\tsubl a5@(%d),d6" % off)
        a("\taddl d6,a0@(%d)" % dst)
    a("\tlea _phase_weight_of,a4")
    a("\tmovel d7,d0")
    a("\taddw d0,d0")
    a("\taddw d0,d0")                           # q*4
    a("\tmovel a4@(0,d0:l),d6")
    a("\taddql #1,a0@(%d,d0:l)" % CNT)
    a("\tmovel d5,d0")
    a("\taddw d0,d0")
    a("\taddw d0,d0")                           # p*4
    a("\tsubl a4@(0,d0:l),d6")
    a("\taddl d6,a0@(%d)" % PH)
    a("\tsubql #1,a0@(%d,d0:l)" % CNT)
    a("\tmoveq #7,d0")
    a("\tandl d7,d0")
    a("\tcmpw #4,d0")
    a("\tjne Lmm_pq")
    rook_bit("d2", "d6", "d0")                  # a new rook: rook_files[c] += 1 << 4*file(to)
    colour4("d5", "d0")
    a("\taddl d6,a0@(%d,d0:l)" % RF)
    a("Lmm_pq:")
    a("\tmovel d7,d5")
    a("\tjra Lmm_list")
    a("Lmm_nopromo:")
    a("\tbtst #20,d3")                          # F_DOUBLE: the new en passant square
    a("\tjeq Lmm_list")
    a("\tmovel d1,d0")
    a("\taddl d2,d0")
    a("\tlsrl #3,d0")                           # (from + to) / 2
    a("\tmovel d0,a0@(%d)" % (Lo["B_EP"] - R))
    a("\tmoveq #7,d6")
    a("\tandl d6,d0")
    a("\taddw d0,d0")
    a("\taddw d0,d0")
    a("\tlea _z_ep_lo,a4")
    a("\tmovel a4@(0,d0:l),d6")
    a("\teorl d6,a0@(%d)" % K0)
    a("\tlea _z_ep_hi,a4")
    a("\tmovel a4@(0,d0:l),d6")
    a("\teorl d6,a0@(%d)" % K1)
    a("\tjra Lmm_list")
    a("Lmm_mr:")
    a("\tcmpw #4,d7")
    a("\tjne Lmm_mk")
    rook_bit("d2", "d6", "d0")                  # rook_files[c] += 1 << 4*file(to) - 1 << 4*file(from)
    rook_bit("d1", "d7", "d0")
    a("\tsubl d7,d6")
    colour4("d5", "d0")
    a("\taddl d6,a0@(%d,d0:l)" % RF)
    a("\tjra Lmm_list")
    a("Lmm_mk:")
    a("\tcmpw #6,d7")
    a("\tjne Lmm_list")
    a("\tmovel d2,d0")
    a("\tlsrl #2,d0")
    a("\tlea a0@(%d),a4" % (Lo["B_KING"] - R))
    a("\tmovel d4,d6")
    a("\taddw d6,d6")
    a("\taddw d6,d6")
    a("\tmovel d0,a4@(0,d6:l)")                 # king[us] = to
    a("Lmm_list:")                              # squares, pidx and the mover's list entry
    a("\tmovel a6@(0,d1:l),d7")
    a("\tmovel d5,a1@(0,d2:l)")
    a("\tclrl a1@(0,d1:l)")
    a("\tmovel d7,a6@(0,d2:l)")
    colour4("d5", "d0")
    a("\taddw d0,d0")
    a("\taddw d0,d0")
    a("\taddw d0,d0")
    a("\taddw d0,d0")                           # c*64
    a("\taddw d7,d7")
    a("\taddw d7,d7")
    a("\taddw d7,d0")                           # c*64 + slot*4
    a("\tmovel d2,d6")
    a("\tlsrl #2,d6")
    a("\tlea a6@(%d),a4" % (Lo["B_PLIST"] - Lo["B_PIDX"]))
    a("\tmovel d6,a4@(0,d0:l)")                 # plist[c][slot] = to
    # castling rights
    a("\tmovel a0@(%d),d6" % (Lo["B_CASTLE"] - R))
    a("\tjeq Lmm_side")
    a("\tlea _castle_mask,a4")
    a("\tmovel d6,d0")
    a("\tandl a4@(0,d1:l),d0")
    a("\tandl a4@(0,d2:l),d0")
    a("\tcmpl d6,d0")
    a("\tjeq Lmm_side")
    a("\taddw d6,d6")
    a("\taddw d6,d6")
    a("\tmovel d0,d7")
    a("\taddw d7,d7")
    a("\taddw d7,d7")
    for sym, off in (("_z_castle_lo", K0), ("_z_castle_hi", K1)):
        a("\tlea %s,a4" % sym)
        a("\tmovel a4@(0,d6:l),d5")
        a("\teorl d5,a0@(%d)" % off)
        a("\tmovel a4@(0,d7:l),d5")
        a("\teorl d5,a0@(%d)" % off)
    a("\tmovel d0,a0@(%d)" % (Lo["B_CASTLE"] - R))
    a("Lmm_side:")
    a("\tmoveq #1,d0")
    a("\teorl d0,a0@(%d)" % (Lo["B_SIDE"] - R))
    a("\ttstl d4")
    a("\tjeq Lmm_white")
    a("\taddql #1,a0@(%d)" % (Lo["B_FULLMOVE"] - R))
    a("Lmm_white:")
    a("\taddql #1,a0@(%d)" % (Lo["B_PLY"] - R))
    a("\tmoveml sp@+,%s" % RESTORE)
    a("\trts")
    return "\n".join(L) + "\n"


def unmakemove000():
    """void unmake_move_68k(Board *b) for the 68000 and 68010, written for them (17 Dec 2026):
    board.c unmake_move_c() for every move but en passant and castling, with the scaled square
    numbers and base registers of makemove000()."""
    Lo = LAYOUT
    R = 1600
    CNT = Lo["B_COUNT"] - R
    L = []
    a = L.append
    a("| unmake_move_68k(b) for the 68000: board.c unmake_move_c() for every move but en passant")
    a("| and castling (those jump to the C, the board untouched). Generated by")
    a("| m68k/gen/gen_asm68k.py; do not edit.")
    a("| a0 board + %d, a1 squares, a2 undo record, a5 pcount, a6 pidx; d1 from*4, d2 to*4," % R)
    a("| d3 m, d4 side, d5 piece, d7 slot.")
    a("\t.text")
    a("\t.align 1")
    a("\t.globl _unmake_move_68k")
    a("_unmake_move_68k:")
    a("\tmovel sp@(4),a0")
    a("\tmovel a0@(%d),d0" % Lo["B_PLY"])
    a("\tsubql #1,d0")
    a("\tmuluw #%d,d0" % Lo["UNDO_SIZE"])
    a("\tlea a0@(%d),a1" % Lo["B_HIST"])
    a("\taddl d0,a1")
    a("\tmovel a1@,d0")
    a("\tandl #%d,d0" % SPECIAL)
    a("\tjne _unmake_move_c")
    a("\tmoveml %s,sp@-" % SAVE)
    a("\tmovel a1,a2")
    a("\tsubql #1,a0@(%d)" % Lo["B_PLY"])
    a("\tlea a0@(%d),a1" % Lo["B_SQ"])
    a("\tlea a0@(%d),a6" % Lo["B_PIDX"])
    a("\tlea a0@(%d),a5" % Lo["B_PCOUNT"])
    a("\tlea a0@(%d),a0" % R)
    a("\tmovel a2@,d3")
    a("\tmoveq #127,d1")
    a("\tandl d3,d1")
    a("\taddw d1,d1")
    a("\taddw d1,d1")                           # from*4
    a("\tmovel d3,d2")
    a("\tlsrl #5,d2")
    a("\tandl #0x1fc,d2")                       # to*4
    a("\tmoveq #1,d0")
    a("\teorl d0,a0@(%d)" % (Lo["B_SIDE"] - R))
    a("\tmovel a0@(%d),d4" % (Lo["B_SIDE"] - R))
    a("\tjeq Lum_white")
    a("\tsubql #1,a0@(%d)" % (Lo["B_FULLMOVE"] - R))
    a("Lum_white:")
    # a promotion: the new piece on 'to' becomes the pawn again, which then moves back
    a("\tmovel d3,d0")
    a("\tandl #%d,d0" % PROMO)
    a("\tjeq Lum_move")
    a("\tmovel a1@(0,d2:l),d0")
    a("\taddw d0,d0")
    a("\taddw d0,d0")
    a("\tsubql #1,a0@(%d,d0:l)" % CNT)
    a("\tmovel d4,d5")
    a("\taslw #3,d5")
    a("\taddql #1,d5")                          # the side's pawn
    a("\tmovel d5,d0")
    a("\taddw d0,d0")
    a("\taddw d0,d0")
    a("\taddql #1,a0@(%d,d0:l)" % CNT)
    a("\tmovel d5,a1@(0,d2:l)")
    a("Lum_move:")
    # move_back(to, from)
    a("\tmovel a1@(0,d2:l),d5")
    a("\tmovel a6@(0,d2:l),d7")
    a("\tmovel d5,a1@(0,d1:l)")
    a("\tclrl a1@(0,d2:l)")
    a("\tmovel d7,a6@(0,d1:l)")
    a("\tmoveq #8,d0")
    a("\tandl d5,d0")
    a("\taslw #3,d0")                           # c*64
    a("\taddw d7,d7")
    a("\taddw d7,d7")
    a("\taddw d7,d0")
    a("\tmovel d1,d6")
    a("\tlsrl #2,d6")
    PL_PC = Lo["B_PLIST"] - Lo["B_PCOUNT"]
    a("\tmovel d6,a5@(%d,d0:l)" % PL_PC)        # plist[c][slot] = from
    a("\tmoveq #7,d0")
    a("\tandl d5,d0")
    a("\tcmpw #6,d0")
    a("\tjne Lum_cap")
    a("\tlea a0@(%d),a4" % (Lo["B_KING"] - R))
    a("\tmovel d4,d0")
    a("\taddw d0,d0")
    a("\taddw d0,d0")
    a("\tmovel d6,a4@(0,d0:l)")                 # king[us] = from
    a("Lum_cap:")
    # put_back(to, captured, capslot)
    a("\tmovel a2@(4),d5")
    a("\tjeq Lum_state")
    a("\tmovel a2@(8),d7")                      # slot
    a("\tmoveq #8,d0")
    a("\tandl d5,d0")
    a("\tlsrw #1,d0")                           # c*4
    a("\tmovel a5@(0,d0:l),d6")                 # n
    a("\taddql #1,a5@(0,d0:l)")
    a("\tmovel d5,d4")
    a("\taddw d4,d4")
    a("\taddw d4,d4")
    a("\taddql #1,a0@(%d,d4:l)" % CNT)
    a("\taslw #4,d0")                           # c*64
    a("\tcmpl d7,d6")
    a("\tjeq Lum_same")
    a("\tmovel d7,d4")                          # the piece in the slot moves to plist[c][n]
    a("\taddw d4,d4")
    a("\taddw d4,d4")
    a("\taddw d0,d4")
    a("\tmovel a5@(%d,d4:l),d3" % PL_PC)        # moved
    a("\tmovel d6,d4")
    a("\taddw d4,d4")
    a("\taddw d4,d4")
    a("\taddw d0,d4")
    a("\tmovel d3,a5@(%d,d4:l)" % PL_PC)
    a("\taddw d3,d3")
    a("\taddw d3,d3")
    a("\tmovel d6,a6@(0,d3:l)")                 # pidx[moved] = n
    a("Lum_same:")
    a("\taddw d7,d7")
    a("\taddw d7,d7")
    a("\taddw d7,d0")
    a("\tmovel d2,d6")
    a("\tlsrl #2,d6")
    a("\tmovel d6,a5@(%d,d0:l)" % PL_PC)        # plist[c][slot] = to
    a("\tmovel a2@(8),a6@(0,d2:l)")             # pidx[to] = slot
    a("\tmovel d5,a1@(0,d2:l)")
    a("Lum_state:")
    # the board's state back from the record, twelve words by one MOVEM each way
    a("\tmoveml a2@(12),%s" % STATE)
    a("\tmoveml %s,a0@(%d)" % (STATE, Lo["B_CASTLE"] - R))
    a("\tmoveml sp@+,%s" % RESTORE)
    a("\trts")
    return "\n".join(L) + "\n"


def genfull():
    """int gen_full_68k(const Board *b, u32 *moves): the piece loop of movegen.c's generate()
    with tactical == 0 (every pseudo-legal move but castling, which the C appends), in
    generate()'s order: piece list order; per pawn: push (four promotions on the last rank,
    queen, rook, bishop, knight), double push, capture left, capture right, en passant; per
    knight or king the eight steps; per slider its rays, each ray's quiet steps outwards and
    then its capture."""
    L = []
    a = L.append
    F_CAP = F_CAPTURE
    F_DOUBLE = 8 << 17
    a("| gen_full_68k(b, moves): the piece loop of generate() in movegen.c with tactical == 0,")
    a("| the same moves in the same order. Generated by m68k/gen/gen_asm68k.py; do not edit.")
    a("| a0 squares, a1 out, a2 piece list, a3 cell of from, a4 ray cell or pawn target, a5 ray")
    a("| move word, a6 from<<7 or from; d1 from, d2 F_CAPTURE, d3 ep, d4 last rank, d5 pawn")
    a("| step, d6 first enemy code, d7 pieces left - 1. The out start stays on the stack.")
    a("\t.text")
    a("\t.align 1")
    a("\t.globl _gen_full_68k")
    a("_gen_full_68k:")
    a("\tmoveml %s,sp@-" % SAVE)
    a("\tmovel sp@(%d),a4" % (4 + 4 * NSAVE))
    a("\tmovel sp@(%d),a1" % (8 + 4 * NSAVE))
    a("\tlea a4@(%d),a0" % LAYOUT["B_SQ"])
    a("\tmovel a4@(%d),d0" % LAYOUT["B_SIDE"])
    a("\tmovel a4@(%d),d3" % LAYOUT["B_EP"])
    if T68000:                              # a2 is free until the piece list below
        a("\tlea a4@(%d),a2" % LAYOUT["B_PCOUNT"])
        a("\tmovel a2@(0,d0:l:4),d7")
    else:
        a("\tmovel a4@(%d,d0:l:4),d7" % LAYOUT["B_PCOUNT"])
    a("\tmovel d0,d1")
    a("\tasll #6,d1")
    a("\tlea a4@(%d,d1:l),a2" % LAYOUT["B_PLIST"])
    a("\tmovel d0,d6")
    a("\teorw #1,d6")
    a("\tasll #3,d6")
    a("\taddql #1,d6")
    a("\tmovel #%d,d2" % F_CAP)
    a("\ttstl d0")
    a("\tjne Lgf_black")
    a("\tmoveq #16,d5")
    a("\tmoveq #7,d4")
    a("\tjra Lgf_go")
    a("Lgf_black:")
    a("\tmoveq #-16,d5")
    a("\tmoveq #0,d4")
    a("Lgf_go:")
    a("\tsubql #1,d7")
    a("\tjmi Lgf_done")
    a("Lgf_piece:")
    a("\tmovel a2@+,d1")
    a("\tlea a0@(0,d1:l:4),a3")
    a("\tmovel d1,d0")
    a("\tasll #7,d0")
    a("\torl d1,d0")
    a("\tmovel d0,a6")
    a("\tmovel a3@,d0")
    a("\tandw #7,d0")
    a("\tcmpw #1,d0")
    a("\tjeq Lgf_pawn")
    a("\tcmpw #2,d0")
    a("\tjeq Lgf_knight")
    a("\tcmpw #3,d0")
    a("\tjeq Lgf_bishop")
    a("\tcmpw #4,d0")
    a("\tjeq Lgf_rook")
    a("\tcmpw #5,d0")
    a("\tjeq Lgf_queen")
    for name, steps in (("king", KING), ("knight", KNIGHT)):
        if name == "knight":
            a("Lgf_knight:")
        for i, st in enumerate(steps):
            occ, nxt = "Lgf_%s_o%d" % (name, i), "Lgf_%s_%d" % (name, i)
            a("\tmovel a3@(%d),d0" % (4 * st))
            a("\tjne %s" % occ)
            a("\tmovel #%d,d0" % (st * 128))
            a("\taddl a6,d0")
            a("\tmovel d0,a1@+")
            a("\tjra %s" % nxt)
            a(occ + ":")
            a("\tsubl d6,d0")
            a("\tcmpl #5,d0")
            a("\tjhi %s" % nxt)
            a("\tmovel #%d,d0" % (st * 128 + F_CAP))
            a("\taddl a6,d0")
            a("\tmovel d0,a1@+")
            a(nxt + ":")
        a("\tjra Lgf_next")
    for name, dirs in (("bishop", BISHOP), ("rook", ROOK), ("queen", QUEEN)):
        a("Lgf_%s:" % name)
        for i, d in enumerate(dirs):
            walk, occ, nxt = ("Lgf_%s_w%d" % (name, i), "Lgf_%s_o%d" % (name, i),
                              "Lgf_%s_%d" % (name, i))
            a("\tmovel a3,a4")
            a("\tmovel a6,a5")
            a(walk + ":")
            a("\taddaw #%d,a4" % (4 * d))
            a("\taddal #%d,a5" % (d * 128))
            a("\tmovel a4@,d0")
            a("\tjne %s" % occ)
            a("\tmovel a5,a1@+")
            a("\tjra %s" % walk)
            a(occ + ":")
            a("\tsubl d6,d0")
            a("\tcmpl #5,d0")
            a("\tjhi %s" % nxt)
            a("\tmovel a5,d0")
            a("\taddl d2,d0")
            a("\tmovel d0,a1@+")
            a(nxt + ":")
        a("\tjra Lgf_next")

    def add_pawn(flags_reg_or_zero, tag):
        """d0 = from | to<<7 (or F_CAPTURE); one move, or four promotions on the last rank."""
        # expects: a4 = to (as int), d0 = word without promotion; uses the stack for nothing
        a("\tmovel a4,d1")                    # d1 reused: from is in a6 too
        a("\tasrl #4,d1")
        a("\tcmpl d4,d1")
        a("\tjne Lgf_%s_one" % tag)
        for promo in (5, 4, 3, 2):            # QUEEN, ROOK, BISHOP, KNIGHT
            a("\tmovel d0,d1")
            a("\torl #%d,d1" % (promo << 14))
            a("\tmovel d1,a1@+")
        a("\tjra Lgf_%s_end" % tag)
        a("Lgf_%s_one:" % tag)
        a("\tmovel d0,a1@+")
        a("Lgf_%s_end:" % tag)
        a("\tmovel a6,d1")                    # from back into d1
        a("\tmoveq #127,d0")
        a("\tandl d0,d1")

    a("Lgf_pawn:")
    a("\tmovel d1,d0")
    a("\taddl d5,d0")
    a("\tmovel d0,a4")                        # to = from + fwd
    a("\ttstl a0@(0,d0:l:4)")
    a("\tjne Lgf_pcap")
    if T68000:                                # the index was shifted in place: reload
        a("\tmovel a4,d0")
    a("\tasll #7,d0")
    a("\torl d1,d0")
    add_pawn(None, "push")
    # double push: from on the start rank (last rank ^ 6) and the square beyond empty
    a("\tmovel d1,d0")
    a("\tasrl #4,d0")
    a("\tmoveq #6,d6")
    a("\teorl d4,d6")
    a("\tcmpl d6,d0")
    a("\tjne Lgf_pfix")
    a("\tmovel a4,d0")
    a("\taddl d5,d0")
    a("\ttstl a0@(0,d0:l:4)")
    a("\tjne Lgf_pfix")
    if T68000:
        a("\tmovel a4,d0")
        a("\taddl d5,d0")
    a("\tasll #7,d0")
    a("\torl d1,d0")
    a("\torl #%d,d0" % F_DOUBLE)
    a("\tmovel d0,a1@+")
    a("Lgf_pfix:")
    # d6 was borrowed: first enemy code again (them*8 + 1 = 8 - 8*us + 1; us from d4: 7 white)
    a("\tmoveq #9,d6")
    a("\ttstl d4")
    a("\tjne Lgf_pcap")
    a("\tmoveq #1,d6")
    a("Lgf_pcap:")
    for side, off in (("l", -1), ("r", 1)):
        nxt = "Lgf_pc_%s" % side
        a("\tmovel a4,d0")
        a("\tmovel a0@(%d,d0:l:4),d0" % (4 * off))
        a("\tsubl d6,d0")
        a("\tcmpl #5,d0")
        a("\tjhi %s" % nxt)
        a("\tmovel a4,d0")
        a("\taddql #1,d0" if off == 1 else "\tsubql #1,d0")
        a("\tmovel d0,a4")
        a("\tasll #7,d0")
        a("\torl d1,d0")
        a("\torl d2,d0")
        add_pawn(None, "cap" + side)
        a("\tmovel a4,d0")                    # a4 back to the push square
        a("\tsubql #1,d0" if off == 1 else "\taddql #1,d0")
        a("\tmovel d0,a4")
        a(nxt + ":")
    a("\tcmpl #127,d3")
    a("\tjeq Lgf_next")
    a("\tmovel a4,d0")
    a("\tsubql #1,d0")
    a("\tcmpl d3,d0")
    a("\tjeq Lgf_ep")
    a("\taddql #2,d0")
    a("\tcmpl d3,d0")
    a("\tjne Lgf_next")
    a("Lgf_ep:")
    a("\tmovel d3,d0")
    a("\tasll #7,d0")
    a("\torl d1,d0")
    a("\torl #%d,d0" % (F_CAP | F_EP))
    a("\tmovel d0,a1@+")
    a("Lgf_next:")
    a("\tdbra d7,Lgf_piece")
    a("Lgf_done:")
    a("\tmovel a1,d0")
    a("\tsubl sp@(%d),d0" % (8 + 4 * NSAVE))
    a("\tasrl #2,d0")
    a("\tmoveml sp@+,%s" % RESTORE)
    a("\trts")
    return "\n".join(L) + "\n"


def genfull000():
    """int gen_full_68k(const Board *b, u32 *moves) for the 68000 and 68010, written for them
    (17 Dec 2026) rather than translated: the piece loop of movegen.c's generate() with
    tactical == 0, the same moves in the same order (see genfull()). As in the 68000 capture
    generator: one copy of the loop for each side, so that the pawn's direction, its start and
    promotion ranks and the piece codes are constants and its targets fixed displacements; the
    cells read and tested as their low byte, the enemy test by BTST in a bit mask of the enemy's
    codes; each piece's move word built once (from | from << 7), a step's quiet move one LEA from
    it, a slider's ray word stepped by an LEA. The en passant square less the pawn's
    step is taken once per call, so that a pawn tests it with one subtraction; with no en passant
    square it is a number no pawn can match."""
    L = []
    a = L.append
    a("| gen_full_68k(b, moves) for the 68000: the piece loop of generate() in movegen.c with")
    a("| tactical == 0, the same moves in the same order. Generated by m68k/gen/gen_asm68k.py; do")
    a("| not edit.")
    a("| a0 squares, a1 out, a2 piece list, a3 cell of from, a4 ray cell or move, a5 the ray word,")
    a("| a6 the piece move word (from | from << 7); d1 from, d3 the en passant square less the pawn")
    a("| step, d4 scratch, d5 the en passant square, d6 the enemy codes as a bit mask, d7 pieces left - 1.")
    a("| The out start stays on the stack.")
    a("\t.text")
    a("\t.align 1")
    a("\t.globl _gen_full_68k")
    a("_gen_full_68k:")
    a("\tmoveml %s,sp@-" % SAVE)
    arg = 4 + 4 * NSAVE
    a("\tmovel sp@(%d),a4" % arg)
    a("\tmovel sp@(%d),a1" % (arg + 4))
    a("\tlea a4@(%d),a0" % LAYOUT["B_SQ"])
    a("\tmovel a4@(%d),d5" % LAYOUT["B_EP"])
    a("\ttstl a4@(%d)" % LAYOUT["B_SIDE"])
    a("\tjne Lgf_b_start")
    for c, col in ((0, "w"), (1, "b")):
        F = 16 if c == 0 else -16
        own = 8 * c
        mask = 0x7E00 if c == 0 else 0x7E             # the enemy's codes 1-6 (+8 for Black)
        promo_from = (96, 112) if c == 0 else (16, 32)  # from on these ranks: the push promotes
        start = (16, 32) if c == 0 else (96, 112)       # the start rank: a double push
        t = "Lgf_%s" % col
        a("%s_start:" % t)
        a("\tmovel a4@(%d),d7" % (LAYOUT["B_PCOUNT"] + 4 * c))
        a("\tlea a4@(%d),a2" % (LAYOUT["B_PLIST"] + 64 * c))
        a("\tmovel #%d,d6" % mask)
        a("\tmovel #0x4000,d3")                          # no en passant: out of every pawn's reach
        a("\tcmpl #127,d5")
        a("\tjeq %s_ep" % t)
        a("\tmoveq #%d,d3" % -F)
        a("\taddl d5,d3")                                # the en passant square - the step
        a("%s_ep:" % t)
        a("\tsubql #1,d7")
        a("\tjmi Lgf_done")
        a("%s_piece:" % t)
        a("\tmovel a2@+,d1")
        a("\tmovel d1,d0")
        a("\taddw d0,d0")
        a("\taddw d0,d0")
        a("\tlea a0@(0,d0:l),a3")
        a("\tmovel d1,d0")
        a("\tlslw #7,d0")
        a("\torw d1,d0")
        a("\tmovel d0,a6")                               # from | from << 7
        a("\tmoveb a3@(3),d0")
        a("\tcmpb #%d,d0" % (own + 1))
        a("\tjeq %s_pawn" % t)
        for kind, name in ((2, "knight"), (3, "bishop"), (4, "rook"), (5, "queen")):
            a("\tcmpb #%d,d0" % (own + kind))
            a("\tjeq %s_%s" % (t, name))
        for name, steps in (("king", KING), ("knight", KNIGHT)):
            if name == "knight":
                a("%s_knight:" % t)
            for i, st in enumerate(steps):
                occ, nxt = "%s_%s_o%d" % (t, name, i), "%s_%s_%d" % (t, name, i)
                a("\tmoveb a3@(%d),d0" % (4 * st + 3))
                a("\tjne %s" % occ)
                a("\tlea a6@(%d),a4" % (st * 128))
                a("\tmovel a4,a1@+")
                a("\tjra %s" % nxt)
                a(occ + ":")
                a("\tbtst d0,d6")
                a("\tjeq %s" % nxt)
                a("\tlea a6@(%d),a4" % (st * 128))
                a("\tmovel a4,d0")
                a("\tbset #17,d0")                       # F_CAPTURE
                a("\tmovel d0,a1@+")
                a(nxt + ":")
            a("\tjra %s_next" % t)
        for name, dirs in (("bishop", BISHOP), ("rook", ROOK), ("queen", QUEEN)):
            a("%s_%s:" % (t, name))
            for i, d in enumerate(dirs):
                walk, occ, nxt = ("%s_%s_w%d" % (t, name, i), "%s_%s_o%d" % (t, name, i),
                                  "%s_%s_%d" % (t, name, i))
                a("\tmovel a3,a4")
                a("\tmovel a6,a5")
                a(walk + ":")
                a("\tlea a4@(%d),a4" % (4 * d))
                a("\tlea a5@(%d),a5" % (d * 128))
                a("\tmoveb a4@(3),d0")
                a("\tjne %s" % occ)
                a("\tmovel a5,a1@+")
                a("\tjra %s" % walk)
                a(occ + ":")
                a("\tbtst d0,d6")
                a("\tjeq %s" % nxt)
                a("\tmovel a5,d0")
                a("\tbset #17,d0")
                a("\tmovel d0,a1@+")
                a(nxt + ":")
            a("\tjra %s_next" % t)

        def promos(tag):
            """d0 = the move word without a promotion: the four promotions, queen first."""
            for promo in (5, 4, 3, 2):                   # QUEEN, ROOK, BISHOP, KNIGHT
                a("\tmovel d0,d4")
                a("\taddl #%d,d4" % (promo << 14))
                a("\tmovel d4,a1@+")

        a("%s_pawn:" % t)
        a("\tcmpw #%d,d1" % promo_from[0])
        a("\tjcs %s_plain" % t)
        a("\tcmpw #%d,d1" % promo_from[1])
        a("\tjcs %s_promo" % t)
        a("%s_plain:" % t)
        a("\ttstb a3@(%d)" % (4 * F + 3))
        a("\tjne %s_caps" % t)                           # the push square taken
        a("\tlea a6@(%d),a4" % (F * 128))
        a("\tmovel a4,a1@+")
        a("\tcmpw #%d,d1" % start[0])
        a("\tjcs %s_caps" % t)
        a("\tcmpw #%d,d1" % start[1])
        a("\tjcc %s_caps" % t)
        a("\ttstb a3@(%d)" % (8 * F + 3))
        a("\tjne %s_caps" % t)
        a("\tlea a6@(%d),a4" % (2 * F * 128))
        a("\tmovel a4,d0")
        a("\tbset #20,d0")                               # F_DOUBLE
        a("\tmovel d0,a1@+")
        a("%s_caps:" % t)
        for side, off in (("l", F - 1), ("r", F + 1)):
            nxt = "%s_pc_%s" % (t, side)
            a("\tmoveb a3@(%d),d0" % (4 * off + 3))
            a("\tbtst d0,d6")
            a("\tjeq %s" % nxt)
            a("\tlea a6@(%d),a4" % (off * 128))
            a("\tmovel a4,d0")
            a("\tbset #17,d0")
            a("\tmovel d0,a1@+")
            a(nxt + ":")
        a("\tmovel d3,d0")                               # en passant: ep - step = from -+ 1
        a("\tsubl d1,d0")
        a("\taddql #1,d0")
        a("\tjeq %s_epm" % t)
        a("\tsubql #2,d0")
        a("\tjne %s_next" % t)
        a("%s_epm:" % t)
        a("\tmovel d5,d0")
        a("\tlslw #7,d0")
        a("\torw d1,d0")
        a("\torl #%d,d0" % (F_CAPTURE | F_EP))
        a("\tmovel d0,a1@+")
        a("\tjra %s_next" % t)
        a("%s_promo:" % t)                               # the push and the captures promote
        a("\ttstb a3@(%d)" % (4 * F + 3))
        a("\tjne %s_pcaps" % t)
        a("\tlea a6@(%d),a4" % (F * 128))
        a("\tmovel a4,d0")
        promos("push")
        a("%s_pcaps:" % t)
        for side, off in (("l", F - 1), ("r", F + 1)):
            nxt = "%s_pp_%s" % (t, side)
            a("\tmoveb a3@(%d),d0" % (4 * off + 3))
            a("\tbtst d0,d6")
            a("\tjeq %s" % nxt)
            a("\tlea a6@(%d),a4" % (off * 128))
            a("\tmovel a4,d0")
            a("\tbset #17,d0")
            promos("cap" + side)
            a(nxt + ":")
        a("%s_next:" % t)                                # (no en passant onto the last rank)
        a("\tdbra d7,%s_piece" % t)
        a("\tjra Lgf_done")
    a("Lgf_done:")
    a("\tmovel a1,d0")
    a("\tsubl sp@(%d),d0" % (arg + 4))
    a("\tasrl #2,d0")
    a("\tmoveml sp@+,%s" % RESTORE)
    a("\trts")
    return "\n".join(L) + "\n"


def mop_up(a, b, d7, tmp, sum_, aux, out):
    """The mop-up term of eval.c eval_sums() for a board (address register b) on which at least one
    side has no pawns: added to d7, the end-game sum; then on to the label out.

    The C multiplies: four material values by two counts each, and the centre and king distances
    by their weights, ten products of 32 bits. Here every product is read from a table that
    eval_init() builds from the same weights: mop_material[kind][count difference + 16],
    mop_edge[square] and mop_kings[square difference + 119]. Kinds of equal count, the common
    case, cost a compare. White's surplus in pieces is Black's deficit, so one sum serves both
    sides, and only one of them can be a rook ahead."""
    Lo = LAYOUT

    def index(op, disp, dst):
        """op aux@(disp + 2 * tmp),dst; the 68000 has no scaled index."""
        if T68000:
            a("\taddl %s,%s" % (tmp, tmp))
            a("\t%s %s@(%d,%s:l),%s" % (op, aux, disp, tmp, dst))
        else:
            a("\t%s %s@(%d,%s:l:2),%s" % (op, aux, disp, tmp, dst))

    a("\tlea _mop_material+%d,%s" % (2 * 64 + 32, aux))   # row 2 (rooks), difference 0
    a("\tmoveq #0,%s" % sum_)
    for k in range(2, 6):                                # knight .. queen
        a("\tmoveq #0,%s" % tmp)
        a("\tmoveb %s@(%d),%s" % (b, Lo["B_COUNT"] + 4 * k + 3, tmp))
        a("\tsubb %s@(%d),%s" % (b, Lo["B_COUNT"] + 4 * (8 + k) + 3, tmp))
        a("\tjeq Lev_mk%d" % k)
        a("\textw %s" % tmp)
        a("\textl %s" % tmp)
        index("addw", 64 * (k - 4), sum_)
        a("Lev_mk%d:" % k)
    a("\textl %s" % sum_)
    for c in (0, 1):                                     # the side ahead
        o = 1 - c
        nxt = "Lev_mop1" if c == 0 else out
        if c == 1:
            a("\tnegl %s" % sum_)
        a("\tcmpl _W+16,%s" % sum_)                     # W.material[ROOK]
        a("\tjlt %s" % nxt)
        a("\ttstb %s@(%d)" % (b, Lo["B_COUNT"] + 4 * (8 * o + 1) + 3))   # the other side's pawns
        a("\tjne %s" % out)
        a("\tlea _mop_edge,%s" % aux)
        a("\tmovel %s@(%d),%s" % (b, Lo["B_KING"] + 4 * o, tmp))
        index("movew", 0, sum_)
        a("\textl %s" % sum_)
        a("\t%s %s,%s" % ("addl" if c == 0 else "subl", sum_, d7))
        a("\tmovel %s@(%d),%s" % (b, Lo["B_KING"] + 4 * o, tmp))
        a("\tsubl %s@(%d),%s" % (b, Lo["B_KING"] + 4 * c, tmp))
        a("\tlea _mop_kings+238,%s" % aux)
        index("movew", 0, sum_)
        a("\textl %s" % sum_)
        a("\t%s %s,%s" % ("addl" if c == 0 else "subl", sum_, d7))
        a("\tjra %s" % out)
        if c == 0:
            a("Lev_mop1:")


def pawn_ending(a, b, pe, d7, tmp, n, cnt, aux, base):
    """The pawn-ending terms of eval.c eval_sums() (only kings and pawns on the board), added to
    d7: 64 for each pawn of the difference, and 512 for each passer that the defending king
    cannot catch (the rule of the square: its distance to the queening square, from king_dist[],
    is more than the passer's moves, one more when the defender is to move)."""
    Lo = LAYOUT
    a("\tmovel %s@(%d),%s" % (b, Lo["B_COUNT"] + 4 * 1, tmp))
    a("\tsubl %s@(%d),%s" % (b, Lo["B_COUNT"] + 4 * 9, tmp))
    a("\tasll #6,%s" % tmp)
    a("\taddl %s,%s" % (tmp, d7))
    a("\tlea _king_dist,%s" % base)
    for c in (0, 1):
        o = 1 - c
        t = "Lev_sq%d" % c
        a("\tmoveq #0,%s" % cnt)
        a("\tmoveb %s@(%d),%s" % (pe, PE["npass"] + c, cnt))
        a("\tjeq %s_end" % t)
        a("\tlea %s@(%d),%s" % (pe, PE["passer"] + 8 * c, aux))
        a("\tsubql #1,%s" % cnt)
        a("%s_loop:" % t)
        a("\tmoveq #0,%s" % n)
        a("\tmoveb %s@+,%s" % (aux, n))                  # the passer; its stop square is one on
        a("\tmoveq #7,%s" % tmp)
        a("\tandl %s,%s" % (n, tmp))                     # its file
        a("\tlsrw #4,%s" % n)                           # its rank 0..7
        if c == 0:
            a("\taddl #112,%s" % tmp)                   # the queening square
            a("\tsubqw #7,%s" % n)
            a("\tnegw %s" % n)
        # n = 8 - r, r the stop square's relative rank: 7 - the pawn's own
        a("\tcmpw #4,%s" % n)
        a("\tjgt %s_next" % t)                          # r < 4: not yet on the 5th rank
        a("\tsubl %s@(%d),%s" % (b, Lo["B_KING"] + 4 * o, tmp))
        a("\tmoveb %s@(119,%s:l),%s" % (base, tmp, tmp))
        a("\textw %s" % tmp)
        a("\tsubw %s,%s" % (n, tmp))                     # distance - n
        a("\tcmpb #%d,%s@(%d)" % (c, b, Lo["B_SIDE"] + 3))
        a("\tjeq %s_own" % t)
        a("\tsubqw #1,%s" % tmp)                        # the defender to move
        a("%s_own:" % t)
        a("\ttstw %s" % tmp)
        a("\tjle %s_next" % t)
        a("\t%s #512,%s" % ("addl" if c == 0 else "subl", d7))
        a("%s_next:" % t)
        a("\tdbra %s,%s_loop" % (cnt, t))
        a("%s_end:" % t)


def evaluate68k():
    """int evaluate_68k(const Board *b): eval.c evaluate_c() when none of Willi II's eval_mobility,
    eval_king_attack, eval_piece_terms is on, but for king and pawn against king, which the C looks up
    in its bitbase. The common case, pawns on both sides and a piece on the board, runs straight through;
    the end games are out of line (mop_up(), pawn_ending(); 22 Dec 2026)."""
    Lo = LAYOUT
    L = []
    a = L.append
    a("| evaluate_68k(b): eval.c evaluate_c() for every position but king and pawn")
    a("| against king, with no network and no C-only Willi II term on; those jump to the C.")
    a("| Generated by m68k/gen/gen_asm68k.py;")
    a("| do not edit.")
    a("| a0 board, a1 squares, a2 pawn entry, a3 weights; d6 mg, d7 eg (White minus Black),")
    a("| d4 d5 the side terms, d2 d3 d0 d1 scratch.")
    a("\t.text")
    a("\t.align 1")
    a("\t.globl _evaluate_68k")
    a("_evaluate_68k:")
    a("\ttstl _eval_net")                              # the network (c/net.c), which has routines on the 68000 only
    a("\tjne _evaluate_c")
    a("\tmovel sp@(4),a0")
    # PasserKings is computed here (after the side terms); PawnEndings only matters at phase 0,
    # and so does KPK, which Lev_p0 tests (Willi II, 17 and 22 Dec 2026).
    a("\ttstl _eval_pawn_endings")
    a("\tjeq Lev_pe")
    a("\ttstl a0@(%d)" % Lo["B_PHASE"])
    a("\tjeq Lev_p0")
    a("Lev_pe:")
    a("\ttstl _eval_mobility")                         # Willi II terms (17 Dec 2026): the C
    a("\tjne _evaluate_c")
    a("\ttstl _eval_king_attack")
    a("\tjne _evaluate_c")
    a("\ttstl _eval_piece_terms")
    a("\tjne _evaluate_c")
    a("\ttstl a0@(%d)" % (Lo["B_COUNT"] + 4 * 1))     # white pawns
    a("\tjeq Lev_np")
    a("\ttstl a0@(%d)" % (Lo["B_COUNT"] + 4 * 9))     # black pawns
    a("\tjeq Lev_np")
    a("\tmoveml #0x3f38,sp@-")                          # d2-d7, a2-a4: 9 registers
    # the pawn entry
    # the index: pkey_lo & pawn_mask, the C's mask (a short: the table's size is the build's,
    # config.h WILLI_PAWN_ENTRIES, at most 65,536 entries; 18 Dec 2026)
    a("\tmoveq #0,d0")
    a("\tmovew a0@(%d),d0" % (Lo["B_PKEY"] + 2))
    a("\tandw _pawn_mask,d0")
    a("\tmovel d0,d1")                                  # i * 38 = i*32 + i*4 + i*2
    a("\tasll #5,d0")
    a("\taddl d1,d1")
    a("\taddl d1,d0")
    a("\taddl d1,d1")
    a("\taddl d1,d0")
    a("\tlea _pawn_table,a2")
    a("\taddal d0,a2")
    a("\ttstb a2@(%d)" % PE["used"])
    a("\tjeq Lev_fill")
    a("\tmovel a0@(%d),d0" % Lo["B_PKEY"])
    a("\tcmpl a2@(%d),d0" % PE["lo"])
    a("\tjne Lev_fill")
    a("\tmovel a0@(%d),d0" % (Lo["B_PKEY"] + 4))
    a("\tcmpl a2@(%d),d0" % PE["hi"])
    a("\tjeq Lev_hit")
    a("Lev_fill:")
    a("\tmovel a2,sp@-")
    a("\tmovel a0,sp@-")
    a("\tjbsr _eval_pawn_fill")
    a("\taddql #8,sp")
    a("\tmovel sp@(40),a0")
    a("Lev_hit:")
    a("\tlea a0@(%d),a1" % Lo["B_SQ"])
    a("\tlea _W,a3")
    a("\tmovel a0@(%d),d6" % Lo["B_PSQ"])
    a("\taddl a2@(%d),d6" % PE["mg"])
    a("\tmovel a0@(%d),d7" % (Lo["B_PSQ"] + 4))
    a("\taddl a2@(%d),d7" % PE["eg"])
    a("Lev_go:")
    for c in (0, 1):
        o = 1 - c
        back, fwd = (0, 16) if c == 0 else (7, -16)
        pawn = c * 8 + 1
        t = "Lev%d" % c
        a("\tclrl d4")
        a("\tclrl d5")
        # rooks on open and half-open files
        a("\tmovel a0@(%d),d3" % (Lo["B_ROOKF"] + 4 * c))
        a("\tjeq %s_bp" % t)
        a("\tclrl d0")
        a("\tmoveb a2@(%d),d0" % (PE["files"] + c))     # own
        a("\tclrl d1")
        a("\tmoveb a2@(%d),d1" % (PE["files"] + o))     # their
        a("\tmovel d0,d2")
        a("\torl d1,d2")
        a("\tnotl d2")
        a("\tandl #255,d2")                              # open: neither side's pawns
        a("\tnotl d0")
        a("\tandl d1,d0")
        a("\tandl #255,d0")                              # half-open: only theirs
        a("\tlea _file_nibbles,a1")
        a("\tmovel a1@(0,d2:l:4),d2")
        a("\tandl d3,d2")
        a("\tmovel a1@(0,d0:l:4),d1")
        a("\tandl d3,d1")
        a("\tlea a0@(%d),a1" % Lo["B_SQ"])
        for reg, kind in (("d2", "open"), ("d1", "half")):
            # nibble_sum: x += x >> 16; x += x >> 8; x += x >> 4; x & 15
            a("\tmovel %s,d0" % reg)
            a("\tclrw d0")
            a("\tswap d0")
            a("\taddl d0,%s" % reg)
            a("\tmovel %s,d0" % reg)
            a("\tlsrl #8,d0")
            a("\taddl d0,%s" % reg)
            a("\tmovel %s,d0" % reg)
            a("\tlsrl #4,d0")
            a("\taddl d0,%s" % reg)
            a("\tmoveq #15,d0")
            a("\tandl d0,%s" % reg)
            # n times the weights (n is small: a loop of adds, exact for any weight)
            a("\tjra %s_%sc" % (t, kind))
            a("%s_%sl:" % (t, kind))
            a("\taddl a3@(%d),d4" % W_OFF["rook_%s_mg" % kind])
            a("\taddl a3@(%d),d5" % W_OFF["rook_%s_eg" % kind])
            a("%s_%sc:" % (t, kind))
            a("\tdbra %s,%s_%sl" % (reg, t, kind))
        a("%s_bp:" % t)
        a("\ttstl _eval_bishop_pair")
        a("\tjeq %s_sh" % t)
        a("\tmoveq #2,d0")
        a("\tcmpl a0@(%d),d0" % (Lo["B_COUNT"] + 4 * (c * 8 + 3)))
        a("\tjgt %s_sh" % t)
        a("\taddl a3@(%d),d4" % W_OFF["bishop_pair_mg"])
        a("\taddl a3@(%d),d5" % W_OFF["bishop_pair_eg"])
        a("%s_sh:" % t)
        # king shield: the king on its back rank, on files a-c or f-h
        a("\tmovel a0@(%d),d0" % (Lo["B_KING"] + 4 * c))
        a("\tmovel d0,d1")
        a("\tasrl #4,d1")
        a("\tcmpl #%d,d1" % back)
        a("\tjne %s_end" % t)
        a("\tmoveq #7,d1")
        a("\tandl d0,d1")                                # kf
        a("\tcmpl #2,d1")
        a("\tjle %s_wing" % t)
        a("\tcmpl #5,d1")
        a("\tjlt %s_end" % t)
        a("%s_wing:" % t)
        a("\tlea a1@(0,d0:l:4),a4")                      # a4: the king cell
        for i, df in enumerate((-1, 0, 1)):
            nxt = "%s_f%d" % (t, i)
            if df == -1:
                a("\ttstl d1")
                a("\tjeq %s" % nxt)                      # no file to the left of a
            if df == 1:
                a("\tcmpl #7,d1")
                a("\tjeq %s" % nxt)                      # none to the right of h
            a("\tmoveq #%d,d0" % pawn)
            a("\tcmpl a4@(%d),d0" % (4 * (df + fwd)))
            a("\tjeq %s" % nxt)
            a("\tcmpl a4@(%d),d0" % (4 * (df + 2 * fwd)))
            a("\tjne %s_n" % nxt)
            a("\tsubl a3@(%d),d4" % W_OFF["shield_two"])
            a("\tjra %s" % nxt)
            a("%s_n:" % nxt)
            a("\tsubl a3@(%d),d4" % W_OFF["shield_none"])
            a(nxt + ":")
        a("%s_end:" % t)
        if c == 0:
            a("\taddl d4,d6")
            a("\taddl d5,d7")
        else:
            a("\tsubl d4,d6")
            a("\tsubl d5,d7")
    # Kings and passed pawns (eval.c, eval_passer_kings; Willi II, 17 Dec 2026): for each
    # passer whose stop square S lies on the 5th rank or beyond (relative rank r >= 4), eg gains
    # (2 x the defending king's distance to S - the own king's) << (r - 3); distances from
    # king_dist[], indexed by the 0x88 difference + 119.
    a("Lev_ps:")
    a("\ttstl _eval_passer_kings")
    a("\tjeq Lev_pkend")
    a("\tlea _king_dist,a4")
    for c in (0, 1):
        o = 1 - c
        fwd = 16 if c == 0 else -16
        t = "Lev_pk%d" % c
        a("\tclrl d3")
        a("\tmoveb a2@(%d),d3" % (PE["npass"] + c))
        a("\tjeq %s_end" % t)
        a("\tlea a2@(%d),a1" % (PE["passer"] + 8 * c))
        a("\tsubql #1,d3")
        a("%s_loop:" % t)
        a("\tclrl d0")
        a("\tmoveb a1@+,d0")
        a("\taddl #%d,d0" % fwd)                         # S, the stop square
        a("\tmovel d0,d1")
        a("\tasrl #4,d1")                                # its rank
        if c == 1:
            a("\tnegl d1")
            a("\taddql #7,d1")                           # relative rank for Black
        a("\tsubql #3,d1")                               # r - 3: the shift, when r >= 4
        a("\tjle %s_next" % t)
        a("\tmovel a0@(%d),d2" % (Lo["B_KING"] + 4 * o))
        a("\tsubl d0,d2")
        a("\tclrl d4")
        a("\tmoveb a4@(119,d2:l),d4")                    # the defending king's distance
        a("\taddl d4,d4")
        a("\tmovel a0@(%d),d2" % (Lo["B_KING"] + 4 * c))
        a("\tsubl d0,d2")
        a("\tclrl d5")
        a("\tmoveb a4@(119,d2:l),d5")                    # the own king's
        a("\tsubl d5,d4")
        a("\tasll d1,d4")
        a("\t%s d4,d7" % ("addl" if c == 0 else "subl"))
        a("%s_next:" % t)
        a("\tdbra d3,%s_loop" % t)
        a("%s_end:" % t)
    a("Lev_pkend:")
    # The sums before the blend, for eval.c evaluate_with_mobility() (Willi III, 19 Dec 2026):
    # after the lazy evaluation's base, the mobility scan's terms are added to these, and the
    # base is not computed a second time, in C.
    a("\tmovel d6,_eval_base_mg")
    a("\tmovel d7,_eval_base_eg")
    a("\tmovel a0,_eval_base_board")
    # (mg * phase + eg * (24 - phase)) / 24, phase capped at 24
    a("\tmovel a0@(%d),d0" % Lo["B_PHASE"])
    a("\tmoveq #24,d1")
    a("\tcmpl d1,d0")
    a("\tjle Lev_ph")
    a("\tmovel d1,d0")
    a("Lev_ph:")
    a("\tsubl d0,d1")
    if T68000:
        # The 68000 multiplies 16 by 16 bits and divides 32 by 16. mg and eg fit in 16 bits
        # in any position a game reaches; when one does not, or the quotient overflows (it
        # cannot: it lies between mg and eg), the C answers the call. d2 is free here.
        for r in ("d6", "d7"):
            a("\tmovew %s,d2" % r)
            a("\textl d2")
            a("\tcmpl %s,d2" % r)
            a("\tjne Lev_wide")
        a("\tmulsw d0,d6")
        a("\tmulsw d1,d7")
        a("\taddl d7,d6")
        a("\tdivsw #24,d6")
        a("\tjvs Lev_wide")
        a("\textl d6")
    else:
        # The 16-bit forms where mg and eg fit (every position a game reaches; 15 Dec 2026):
        # a profile put a sixth of the routine on mulsl/divsl. The quotient lies
        # between mg and eg, so it fits too. Otherwise the long forms, as before.
        for r in ("d6", "d7"):
            a("\tmovew %s,d2" % r)
            a("\textl d2")
            a("\tcmpl %s,d2" % r)
            a("\tjne Lev_long")
        a("\tmulsw d0,d6")
        a("\tmulsw d1,d7")
        a("\taddl d7,d6")
        a("\tdivsw #24,d6")
        a("\textl d6")
        a("\tjra Lev_blend")
        a("Lev_long:")
        a("\tmulsl d0,d6")
        a("\tmulsl d1,d7")
        a("\taddl d7,d6")
        a("\tdivsl #24,d6")
        a("Lev_blend:")
    a("\ttstl a0@(%d)" % Lo["B_SIDE"])
    a("\tjeq Lev_white")
    a("\tnegl d6")
    a("Lev_white:")
    a("\taddl a3@(%d),d6" % W_OFF["tempo"])
    a("\tmovel d6,d0")
    a("\tmoveml sp@+,#0x1cfc")
    a("\trts")
    # Out of line: the end games (22 Dec 2026). A side without pawns: the mop-up term is added to
    # the end-game sum before the rest of the terms, so the common case has no test for it.
    a("Lev_np:")
    a("\ttstl a0@(%d)" % Lo["B_PHASE"])
    a("\tjeq _evaluate_c")                             # PawnEndings off at phase 0: KPK is the C's
    a("\tmoveml #0x3f38,sp@-")
    a("\tjbsr Lev_entry")
    mop_up(a, "a0", "d7", "d0", "d1", "a4", "Lev_go")
    # Kings and pawns only. The king shield is skipped: the middle-game sum has no weight at
    # phase 0.
    a("Lev_p0:")
    for opt in ("mobility", "king_attack", "piece_terms"):
        a("\ttstl _eval_%s" % opt)
        a("\tjne _evaluate_c")
    a("\tmovel a0@(%d),d0" % Lo["B_PCOUNT"])
    a("\taddl a0@(%d),d0" % (Lo["B_PCOUNT"] + 4))
    a("\tsubql #3,d0")
    a("\tjeq _evaluate_c")                             # KPK: the bitbase, in C
    a("\tmoveml #0x3f38,sp@-")
    a("\tjbsr Lev_entry")
    pawn_ending(a, "a0", "a2", "d7", "d0", "d1", "d2", "a4", "a1")
    a("\tjra Lev_ps")
    # the pawn entry to a2, squares and weights to a1 and a3, the sums to d6 and d7
    a("Lev_entry:")
    a("\tmoveq #0,d0")
    a("\tmovew a0@(%d),d0" % (Lo["B_PKEY"] + 2))
    a("\tandw _pawn_mask,d0")
    a("\tmovel d0,d1")
    a("\tasll #5,d0")
    a("\taddl d1,d1")
    a("\taddl d1,d0")
    a("\taddl d1,d1")
    a("\taddl d1,d0")
    a("\tlea _pawn_table,a2")
    a("\taddal d0,a2")
    a("\ttstb a2@(%d)" % PE["used"])
    a("\tjeq Lev_efill")
    a("\tmovel a0@(%d),d0" % Lo["B_PKEY"])
    a("\tcmpl a2@(%d),d0" % PE["lo"])
    a("\tjne Lev_efill")
    a("\tmovel a0@(%d),d0" % (Lo["B_PKEY"] + 4))
    a("\tcmpl a2@(%d),d0" % PE["hi"])
    a("\tjeq Lev_ehit")
    a("Lev_efill:")
    a("\tmovel a0,d2")                                 # kept over the call
    a("\tmovel a2,sp@-")
    a("\tmovel a0,sp@-")
    a("\tjbsr _eval_pawn_fill")
    a("\taddql #8,sp")
    a("\tmoveal d2,a0")
    a("Lev_ehit:")
    a("\tlea a0@(%d),a1" % Lo["B_SQ"])
    a("\tlea _W,a3")
    a("\tmovel a0@(%d),d6" % Lo["B_PSQ"])
    a("\taddl a2@(%d),d6" % PE["mg"])
    a("\tmovel a0@(%d),d7" % (Lo["B_PSQ"] + 4))
    a("\taddl a2@(%d),d7" % PE["eg"])
    a("\trts")
    if T68000:
        a("Lev_wide:")
        a("\tmoveml sp@+,#0x1cfc")
        a("\tjra _evaluate_c")
    return "\n".join(L) + "\n"


def nibble_sum000(a, r, t):
    """r = eval.c nibble_sum(r), r nonzero, with t as scratch; 68000 word and byte forms. The
    eight 4-bit counts add up to at most 15 (ten rooks a side at most), so no partial sum
    carries into the next count: the two words are added, then the two bytes of the sum, then
    its two nibbles. The upper word of r is left undefined; the count is its low word."""
    a("\tmovel %s,%s" % (r, t))
    a("\tswap %s" % t)
    a("\taddw %s,%s" % (t, r))                     # the high word's counts onto the low word's
    a("\tmovew %s,%s" % (r, t))
    a("\tlsrw #8,%s" % t)
    a("\taddw %s,%s" % (t, r))                     # the high byte's onto the low byte's
    a("\tmovew %s,%s" % (r, t))
    a("\tlsrw #4,%s" % t)
    a("\taddw %s,%s" % (t, r))                     # the high nibble's onto the low nibble's
    a("\tandw #15,%s" % r)


def evaluate000():
    """evaluate_68k for the 68000 and 68010 (17 Dec 2026): eval.c evaluate_c() in the same
    common case as the 68020-040 routine, written for the 68000 instead of translated from it.
    A register entry, _evaluate_68k_r (docs/ABI.md: a4 the board, the score back in d0), that
    lives in the convention's scratch registers alone (d0-d3, a0-a2), so that it saves nothing,
    and a C entry that calls it. The quiescence calls the register entry.

    What is done differently from the translated routine, each for a measured cost:
      - the rook terms (about 900 clocks a node, the largest part): the files without own pawns
        are taken once per side as (rooks) AND NOT file_nibbles[own]; the open and half-open
        files then split it by file_nibbles[their] (AND for half-open, the rest for open). Each
        side's open and half-open counts are summed only when they are not zero: an open file
        holds a rook in about 3 % of the calls, a half-open one in about half. The two
        file_nibbles words are read once and serve both sides. Same counts: file_nibbles of a
        file mask is the OR of its files' nibbles, so (rooks & ~F[own]) & ~F[their] is
        rooks & F[~(own | their)] and (rooks & ~F[own]) & F[their] is rooks & F[their & ~own];
      - each side's terms are added to (White) or subtracted from (Black) the middle- and
        end-game sums at once instead of through a side sum: the same values, the 68000's
        additions being exact modulo 2^32 in any order;
      - small values (pawn and bishop counts, the side, the king's square) are read and compared
        as the low byte or word of their int, the bishop-pair switch is tested once, the king's
        wing by BTST in a mask of the files a-c and f-h, the pawn-table index by one MULU;
      - only instruction forms the D-NIX assembler already takes elsewhere in the set (the
        count's decrement as SUBQ.L, which leaves the low word DBRA reads exact);
      - the weights by absolute address (no base register to save)."""
    Lo = LAYOUT
    L = []
    a = L.append
    SQ = Lo["B_SQ"]
    a("| evaluate_68k(b): eval.c evaluate_c() for every position but king and pawn")
    a("| against king, with no C-only Willi II term on; those go to the C. Written for the 68000 by")
    a("| m68k/gen/gen_asm68k.py; do not edit.")
    a("| Register entry _evaluate_68k_r (docs/ABI.md): a4 the board, the score back in d0; it")
    a("| changes only d0-d3 and a0-a2. d2 mg, d3 eg (White minus Black), a2 the pawn entry;")
    a("| a0, a1 the file_nibbles words of White's and Black's pawn files; d0 d1 scratch.")
    a("\t.text")
    a("\t.align 1")
    a("\t.globl _evaluate_68k")
    a("| the C entry: d2, d3, a2 and a4 kept for the C caller")
    a("_evaluate_68k:")
    a("\tmoveml #0x3028,sp@-")                          # d2-d3, a2, a4
    a("\tmovel sp@(20),a4")
    a("\tjbsr _evaluate_68k_r")
    a("\tmoveml sp@+,#0x140c")
    a("\trts")
    a("\t.globl _evaluate_68k_r")
    a("| the register entry")
    a("_evaluate_68k_r:")
    a("\ttstl _eval_net")
    a("\tjgt _net_eval_68k_r")                         # net.s, which comes back for the end games
    a("\tjmi _net_hand_68k_r")                         # -1: the root was far ahead (c/net.c net_prepare())
    a("\t.globl _evaluate_hand_68k_r")
    a("_evaluate_hand_68k_r:")
    # PasserKings is computed here (out of line, Lev_pk), as are the end games (Lev_np, a side
    # without pawns; Lev_p0, kings and pawns); Mobility, KingAttack and PieceTerms are the C's.
    a("\ttstl _eval_pawn_endings")
    a("\tjeq Lev_pe")
    a("\ttstl a4@(%d)" % Lo["B_PHASE"])
    a("\tjeq Lev_p0")
    a("Lev_pe:")
    a("\ttstl _eval_mobility")
    a("\tjne Lev_c")
    a("\ttstl _eval_king_attack")
    a("\tjne Lev_c")
    a("\ttstl _eval_piece_terms")
    a("\tjne Lev_c")
    a("\ttstb a4@(%d)" % (Lo["B_COUNT"] + 4 * 1 + 3))   # white pawns (at most 8: the low byte)
    a("\tjeq Lev_np")
    a("\ttstb a4@(%d)" % (Lo["B_COUNT"] + 4 * 9 + 3))   # black pawns
    a("\tjeq Lev_np")
    # the pawn entry: pawn_table[pkey_lo & pawn_mask], 38 bytes an entry (the mask is the C's:
    # the table's size is the build's, config.h WILLI_PAWN_ENTRIES; 18 Dec 2026)
    a("\tmovew a4@(%d),d0" % (Lo["B_PKEY"] + 2))
    a("\tandw _pawn_mask,d0")
    a("\tmulu #%d,d0" % PE["size"])
    a("\tlea _pawn_table,a2")
    a("\taddal d0,a2")
    a("\ttstb a2@(%d)" % PE["used"])
    a("\tjeq Lev_fill")
    a("\tmovel a4@(%d),d0" % Lo["B_PKEY"])
    a("\tcmpl a2@(%d),d0" % PE["lo"])
    a("\tjne Lev_fill")
    a("\tmovel a4@(%d),d0" % (Lo["B_PKEY"] + 4))
    a("\tcmpl a2@(%d),d0" % PE["hi"])
    a("\tjne Lev_fill")
    a("Lev_hit:")
    a("\tmovel a4@(%d),d2" % Lo["B_PSQ"])
    a("\taddl a2@(%d),d2" % PE["mg"])
    a("\tmovel a4@(%d),d3" % (Lo["B_PSQ"] + 4))
    a("\taddl a2@(%d),d3" % PE["eg"])
    a("Lev_go:")
    # file_nibbles[] of each side's pawn files: White's to a0, Black's to a1
    a("\tlea _file_nibbles,a0")
    for c, dst in ((0, "d1"), (1, "a1")):
        a("\tmoveq #0,d0")
        a("\tmoveb a2@(%d),d0" % (PE["files"] + c))
        a("\taddw d0,d0")
        a("\taddw d0,d0")
        a("\tmovel a0@(0,d0:l),%s" % dst)
    a("\tmovel d1,a0")
    # rooks on open and half-open files
    for c in (0, 1):
        t = "Lev%d" % c
        own, their = ("a0", "a1") if c == 0 else ("a1", "a0")
        add = "addl" if c == 0 else "subl"
        a("\tmovel a4@(%d),d0" % (Lo["B_ROOKF"] + 4 * c))
        a("\tjeq %s_r" % t)
        a("\tmovel %s,d1" % own)
        a("\tnotl d1")
        a("\tandl d1,d0")                                # rooks on files without own pawns
        a("\tjeq %s_r" % t)
        a("\tmovel %s,d1" % their)
        a("\tandl d0,d1")                                # d1: those on half-open files
        a("\teorl d1,d0")                                # d0: those on open files
        a("\tjne %s_open" % t)
        a("%s_half:" % t)
        a("\ttstl d1")
        a("\tjeq %s_r" % t)
        nibble_sum000(a, "d1", "d0")
        a("\tsubql #1,d1")
        a("%s_hl:" % t)
        a("\t%s _W+%d,d2" % (add, W_OFF["rook_half_mg"]))
        a("\t%s _W+%d,d3" % (add, W_OFF["rook_half_eg"]))
        a("\tdbra d1,%s_hl" % t)
        a("%s_r:" % t)
    # the bishop pair
    a("\ttstl _eval_bishop_pair")
    a("\tjeq Lev_sh")
    for c in (0, 1):
        add = "addl" if c == 0 else "subl"
        a("\tmoveq #2,d0")
        a("\tcmpb a4@(%d),d0" % (Lo["B_COUNT"] + 4 * (c * 8 + 3) + 3))   # bishops (low byte)
        a("\tjgt Lev%d_bp" % c)
        a("\t%s _W+%d,d2" % (add, W_OFF["bishop_pair_mg"]))
        a("\t%s _W+%d,d3" % (add, W_OFF["bishop_pair_eg"]))
        a("Lev%d_bp:" % c)
    a("Lev_sh:")
    # king shield (middle game): the king on its back rank, on files a-c or f-h
    for c in (0, 1):
        t = "Lev%d" % c
        sub = "subl" if c == 0 else "addl"
        back = 0 if c == 0 else 0x70
        fwd = 16 if c == 0 else -16
        pawn = c * 8 + 1
        a("\tmovel a4@(%d),d1" % (Lo["B_KING"] + 4 * c))   # a square: its upper word is 0
        if back:
            a("\tmoveq #%d,d0" % back)
            a("\tsubw d0,d1")
        a("\tcmpw #8,d1")
        a("\tjcc %s_end" % t)                            # not on the back rank
        a("\tmoveq #-25,d0")                             # 0xe7: the files a, b, c, f, g, h
        a("\tbtst d1,d0")
        a("\tjeq %s_end" % t)
        a("\tmovel d1,d0")                               # kf
        a("\taddw d0,d0")
        a("\taddw d0,d0")
        a("\tlea a4@(0,d0:l),a0")                        # the cells from a0 at the offsets below
        for i, df in enumerate((-1, 0, 1)):
            nxt = "%s_f%d" % (t, i)
            if df == -1:
                a("\ttstl d1")
                a("\tjeq %s" % nxt)                      # no file to the left of a
            if df == 1:
                a("\tcmpw #7,d1")
                a("\tjeq %s" % nxt)                      # none to the right of h
            cell = SQ + 3 + 4 * (back + df)             # the low byte of the back-rank cell
            a("\tcmpb #%d,a0@(%d)" % (pawn, cell + 4 * fwd))
            a("\tjeq %s" % nxt)
            a("\tcmpb #%d,a0@(%d)" % (pawn, cell + 8 * fwd))
            a("\tjne %s_n" % nxt)
            a("\t%s _W+%d,d2" % (sub, W_OFF["shield_two"]))
            a("\tjra %s" % nxt)
            a("%s_n:" % nxt)
            a("\t%s _W+%d,d2" % (sub, W_OFF["shield_none"]))
            a(nxt + ":")
        a("%s_end:" % t)
    a("Lev_ps:")
    a("\ttstl _eval_passer_kings")
    a("\tjne Lev_pk")
    a("Lev_pkr:")
    # (mg * phase + eg * (24 - phase)) / 24, phase capped at 24, by the 68000's 16-bit multiply
    # and 32-by-16-bit divide where mg and eg fit in 16 bits (in any position a game reaches);
    # otherwise the C answers the call. The quotient lies between mg and eg: no overflow.
    for r in ("d2", "d3"):
        a("\tmovew %s,d0" % r)
        a("\textl d0")
        a("\tcmpl %s,d0" % r)
        a("\tjne Lev_c")
    a("\tmovel a4@(%d),d0" % Lo["B_PHASE"])
    a("\tmoveq #24,d1")
    a("\tcmpl d1,d0")
    # phase >= 24 (17 Dec 2026): mg x 24 / 24 is mg, exactly; no multiply, no divide
    a("\tjge Lev_mg")
    a("\tsubl d0,d1")
    a("\tmulsw d0,d2")
    a("\tmulsw d1,d3")
    a("\taddl d3,d2")
    a("\tdivsw #24,d2")
    a("\tjvs Lev_c")
    a("\textl d2")
    a("Lev_mg:")
    a("\ttstb a4@(%d)" % (Lo["B_SIDE"] + 3))
    a("\tjeq Lev_white")
    a("\tnegl d2")
    a("Lev_white:")
    a("\taddl _W+%d,d2" % W_OFF["tempo"])
    a("\tmovel d2,d0")
    a("\trts")
    # out of line: a pawn-table miss; rooks on open files (rare); the C for everything else
    a("Lev_fill:")
    a("\tmovel a2,sp@-")
    a("\tmovel a4,sp@-")
    a("\tjbsr _eval_pawn_fill")
    a("\taddql #8,sp")
    a("\tjra Lev_hit")
    for c in (0, 1):
        t = "Lev%d" % c
        add = "addl" if c == 0 else "subl"
        a("%s_open:" % t)
        a("\tmovel d1,sp@-")                             # the half-open ones, kept
        nibble_sum000(a, "d0", "d1")
        a("\tsubql #1,d0")
        a("%s_ol:" % t)
        a("\t%s _W+%d,d2" % (add, W_OFF["rook_open_mg"]))
        a("\t%s _W+%d,d3" % (add, W_OFF["rook_open_eg"]))
        a("\tdbra d0,%s_ol" % t)
        a("\tmovel sp@+,d1")
        a("\tjra %s_half" % t)
    # Kings and passed pawns (eval.c, eval_passer_kings; Willi II): for each passer whose stop
    # square S lies on the 5th rank or beyond (relative rank r >= 4), eg gains (2 x the defending
    # king's distance to S - the own king's) << (r - 3), the distances from king_dist[] at the
    # 0x88 difference + 119. Out of line, with d4-d6 saved (the register entry keeps them).
    a("Lev_pk:")
    a("\tmoveml #0x0e00,sp@-")                         # d4-d6
    a("\tlea _king_dist,a1")
    for c in (0, 1):
        o = 1 - c
        fwd = 16 if c == 0 else -16
        t = "Lev_pk%d" % c
        a("\tmoveq #0,d4")
        a("\tmoveb a2@(%d),d4" % (PE["npass"] + c))
        a("\tjeq %s_end" % t)
        a("\tlea a2@(%d),a0" % (PE["passer"] + 8 * c))
        a("\tsubql #1,d4")
        a("%s_loop:" % t)
        a("\tmoveq #0,d0")
        a("\tmoveb a0@+,d0")
        a("\taddl #%d,d0" % fwd)                        # S, the stop square
        a("\tmovel d0,d1")
        a("\tlsrw #4,d1")                               # its rank
        if c == 1:
            a("\tnegw d1")
            a("\taddqw #7,d1")                          # relative rank for Black
        a("\tsubqw #3,d1")                              # r - 3: the shift, when r >= 4
        a("\tjle %s_next" % t)
        a("\tmovel a4@(%d),d5" % (Lo["B_KING"] + 4 * o))
        a("\tsubl d0,d5")
        a("\tmoveq #0,d6")
        a("\tmoveb a1@(119,d5:l),d6")                   # the defending king's distance
        a("\taddl d6,d6")
        a("\tmovel a4@(%d),d5" % (Lo["B_KING"] + 4 * c))
        a("\tsubl d0,d5")
        a("\tmoveq #0,d0")
        a("\tmoveb a1@(119,d5:l),d0")                   # the own king's
        a("\tsubl d0,d6")
        a("\tasll d1,d6")
        a("\t%s d6,d3" % ("addl" if c == 0 else "subl"))
        a("%s_next:" % t)
        a("\tdbra d4,%s_loop" % t)
        a("%s_end:" % t)
    a("\tmoveml sp@+,#0x0070")
    a("\tjra Lev_pkr")
    # Out of line: the end games (22 Dec 2026). A side without pawns: the mop-up term is added to
    # the end-game sum before the rest of the terms, so the common case has no test for it.
    a("Lev_np:")
    a("\ttstl a4@(%d)" % Lo["B_PHASE"])
    a("\tjeq Lev_c")                                   # PawnEndings off at phase 0: KPK is the C's
    a("\tjbsr Lev_entry")
    mop_up(a, "a4", "d3", "d0", "d1", "a0", "Lev_go")
    # Kings and pawns only. The middle-game sum has no weight at phase 0 and is left at 0.
    a("Lev_p0:")
    for opt in ("mobility", "king_attack", "piece_terms"):
        a("\ttstl _eval_%s" % opt)
        a("\tjne Lev_c")
    a("\tmoveb a4@(%d),d0" % (Lo["B_PCOUNT"] + 3))
    a("\taddb a4@(%d),d0" % (Lo["B_PCOUNT"] + 7))
    a("\tcmpb #3,d0")
    a("\tjeq Lev_c")                                   # KPK: the bitbase, in C
    a("\tjbsr Lev_entry")
    pawn_ending(a, "a4", "a2", "d3", "d0", "d1", "d2", "a0", "a1")
    a("\tmoveq #0,d2")
    a("\tjra Lev_ps")
    # the pawn entry to a2, the sums to d2 and d3
    a("Lev_entry:")
    a("\tmovew a4@(%d),d0" % (Lo["B_PKEY"] + 2))
    a("\tandw _pawn_mask,d0")
    a("\tmulu #%d,d0" % PE["size"])
    a("\tlea _pawn_table,a2")
    a("\taddal d0,a2")
    a("\ttstb a2@(%d)" % PE["used"])
    a("\tjeq Lev_efill")
    a("\tmovel a4@(%d),d0" % Lo["B_PKEY"])
    a("\tcmpl a2@(%d),d0" % PE["lo"])
    a("\tjne Lev_efill")
    a("\tmovel a4@(%d),d0" % (Lo["B_PKEY"] + 4))
    a("\tcmpl a2@(%d),d0" % PE["hi"])
    a("\tjeq Lev_ehit")
    a("Lev_efill:")
    a("\tmovel a2,sp@-")
    a("\tmovel a4,sp@-")
    a("\tjbsr _eval_pawn_fill")
    a("\taddql #8,sp")
    a("Lev_ehit:")
    a("\tmovel a4@(%d),d2" % Lo["B_PSQ"])
    a("\taddl a2@(%d),d2" % PE["mg"])
    a("\tmovel a4@(%d),d3" % (Lo["B_PSQ"] + 4))
    a("\taddl a2@(%d),d3" % PE["eg"])
    a("\trts")
    a("Lev_c:")
    a("\tmovel a4,sp@-")
    a("\tjbsr _evaluate_hand_c")
    a("\taddql #4,sp")
    a("\trts")
    return "\n".join(L) + "\n"


def seege68k():
    """int see_ge_scan_68k(Board *b, u32 m, int t): see.c see_ge_scan_c(), step for step
    (its quirks included: a king that may take is lifted twice, and the value of the piece
    on the square after it is read from the emptied square, as the C reads it). The 68000 form
    (17 Dec 2026) takes the promotion kind with a SWAP and compares small values as words."""
    L = []
    a = L.append
    FRAME = 64 + 34 * 8                                 # SeeRays, then 34 lifted pairs
    TO = FRAME                                          # the 68000 form: 'to' kept here too
    if T68000:
        FRAME += 4
    ARG = 4 + 4 * NSAVE + FRAME
    a("| see_ge_scan_68k(b, m, t): see.c see_ge_scan_c(): does the exchange m starts on its")
    a("| square keep at least t? Board lifted and restored as there. Calls see_attacker_68k.")
    a("| Generated by m68k/gen/gen_asm68k.py; do not edit.")
    a("| a2 board, a3 squares, a4 rays (SeeRays on the stack), a5 lifted pairs (square, piece),")
    a("| a6 piece_value; d2 to, d3 side to recapture, d4 bound, d5 on square, d6 upper, d7 k.")
    a("\t.text")
    a("\t.align 1")
    a("\t.globl _see_ge_scan_68k")
    a("_see_ge_scan_68k:")
    a("\tmoveml %s,sp@-" % SAVE)
    a("\tlea sp@(-%d),sp" % FRAME)
    a("\tmovel sp@(%d),a2" % ARG)
    a("\tmovel sp@(%d),d7" % (ARG + 4))                # m, until k needs d7
    a("\tlea a2@(%d),a3" % LAYOUT["B_SQ"])
    a("\tlea _piece_value,a6")
    a("\tmoveq #127,d6")
    a("\tandl d7,d6")                                   # from, until upper needs d6
    a("\tmovel d7,d2")
    a("\tlsrl #7,d2")
    a("\tmoveq #127,d0")
    a("\tandl d0,d2")                                   # to
    if T68000:
        a("\tmovel d2,sp@(%d)" % TO)
    a("\tmoveq #7,d1")
    a("\tbtst #18,d7")                                  # en passant: a pawn
    a("\tjeq Lsg_g")
    a("\tmovel a6@(4),d4")
    a("\tjra Lsg_g1")
    a("Lsg_g:")
    a("\tmovel a3@(0,d2:l:4),d0")
    a("\tandl d1,d0")
    a("\tmovel a6@(0,d0:l:4),d4")                       # gain0
    a("Lsg_g1:")
    a("\tmovel d7,d0")
    if T68000:                                          # (m << 2) >> 16: 24 clocks, not 48
        a("\tlsll #2,d0")
        a("\tswap d0")
        a("\tandl d1,d0")                               # promo
    else:
        a("\tmoveq #14,d5")
        a("\tlsrl d5,d0")
        a("\tandl d1,d0")                               # promo
    a("\tjeq Lsg_np")
    a("\tmovel a6@(0,d0:l:4),d5")
    a("\taddl d5,d4")
    a("\tsubl a6@(4),d4")
    a("\tjra Lsg_b")
    a("Lsg_np:")
    a("\tmovel a3@(0,d6:l:4),d0")
    a("\tandl d1,d0")
    a("\tmovel a6@(0,d0:l:4),d5")                       # on square
    a("Lsg_b:")
    a("\tsubl sp@(%d),d4" % (ARG + 8))                 # bound = gain0 - t
    a("\tjlt Lsg_no")
    a("\tmovel d5,d0")
    a("\tsubl d4,d0")
    a("\tjle Lsg_yes")
    a("\tmovel sp,a4")
    a("\tmoveq #-1,d0")
    for i in range(8):
        a("\tmovel d0,a4@(%d)" % (4 * i))
        a("\tmovel d2,a4@(%d)" % (32 + 4 * i))
    a("\tlea sp@(64),a5")
    a("\tmovel a2@(%d),d3" % LAYOUT["B_SIDE"])

    def lift(r):
        a("\tmovel %s,a5@+" % r)
        if T68000:                                      # the cell address in a0 (free here)
            a("\tmovel %s,a0" % r)
            a("\taddal a0,a0")
            a("\taddal a0,a0")
            a("\taddal a3,a0")
            a("\tmovel a0@,a5@+")
            a("\tclrl a0@")
        else:
            a("\tmovel a3@(0,%s:l:4),a5@+" % r)
            a("\tclrl a3@(0,%s:l:4)" % r)

    def see_lift(r, tag):
        a("\tmoveq #-1,d1")
        for i in range(8):
            a("\tcmpl a4@(%d),%s" % (4 * i, r))
            a("\tjne %s_%d" % (tag, i))
            a("\tmovel %s,a4@(%d)" % (r, 32 + 4 * i))
            a("\tmovel d1,a4@(%d)" % (4 * i))
            a("%s_%d:" % (tag, i))

    def attacker(side_reg):
        if T68000:
            # The register convention (docs/ABI.md): s in d0, by in d1, the rays in a0, the
            # board in a4 and the squares in a3 (after the a2/a4 exchange below); the callee
            # may change d0-d3 and a0-a2, so to, the side and the rays are kept across it.
            # Since 17 Dec 2026 only the side is pushed: 'to' is reloaded from its frame slot
            # and the rays are the frame's base (24 clocks a call less than a MOVEM of three).
            a("\tmovel d2,d0")
            a("\tmovel %s,d1" % side_reg)
            a("\tmovel a4,a0")
            a("\tmovel d3,sp@-")
            a("\tjbsr _see_attacker_68k_r")
            a("\tmovel sp@+,d3")
            a("\tmovel sp@(%d),d2" % TO)
            a("\tmovel sp,a4")
            return
        a("\tpea a4@")
        a("\tmovel %s,sp@-" % side_reg)
        a("\tmovel d2,sp@-")
        a("\tmovel a2,sp@-")
        a("\tjbsr _see_attacker_68k")
        a("\tlea sp@(16),sp")

    a("\tbtst #18,d7")
    a("\tjeq Lsg_lf")
    a("\tmoveq #-16,d1")                                # the pawn taken en passant
    a("\ttstl d3")
    a("\tjeq Lsg_ep")
    a("\tmoveq #16,d1")
    a("Lsg_ep:")
    a("\taddl d2,d1")
    lift("d1")
    a("Lsg_lf:")
    lift("d6")                                          # from
    a("\tmoveq #1,d6")                                  # upper
    a("\teorw #1,d3")
    a("\tmoveq #0,d7")                                  # k
    a("Lsg_loop:")
    a("\tmoveq #127,d0")
    a(("\tcmpw #" if T68000 else "\tcmpl #") + "31,d7")
    a("\tjge Lsg_have")
    attacker("d3")
    a("Lsg_have:")
    a(("\tcmpw #" if T68000 else "\tcmpl #") + "127,d0")
    a("\tjeq Lsg_up")
    a("\tmovel a3@(0,d0:l:4),d1")
    a("\tandl #7,d1")
    a(("\tcmpw #" if T68000 else "\tcmpl #") + "6,d1")
    a("\tjne Lsg_nk")
    lift("d0")                                          # a king: may it take?
    see_lift("d0", "Lsg_kl")
    a("\tmovel d3,d1")
    a("\teorw #1,d1")
    attacker("d1")
    a(("\tcmpw #" if T68000 else "\tcmpl #") + "127,d0")
    a("\tjne Lsg_up")                                   # defended: the sequence ends
    a("\tmovel a5@(-8),d0")                             # s again
    a("Lsg_nk:")
    a("\taddql #1,d7")
    a("\tmovel d5,d1")
    a("\tsubl d4,d1")
    a("\tmovel d1,d4")                                  # bound = on - bound
    a("\teorw #1,d6")                                   # upper = !upper
    a("\tmovel a3@(0,d0:l:4),d1")
    a("\tandl #7,d1")
    a("\tmovel a6@(0,d1:l:4),d5")                       # on = value of the piece on s
    a("\ttstl d6")
    a("\tjeq Lsg_lo")
    a("\ttstl d4")
    a("\tjlt Lsg_nup")
    a("\tjra Lsg_c")
    a("Lsg_lo:")
    a("\ttstl d4")
    a("\tjle Lsg_nup")
    a("Lsg_c:")
    a("\tmovel a3@(0,d0:l:4),d1")
    a("\tandl #7,d1")
    a(("\tcmpw #" if T68000 else "\tcmpl #") + "6,d1")
    a("\tjeq Lsg_nx")
    lift("d0")
    see_lift("d0", "Lsg_sl")
    a("Lsg_nx:")
    a("\teorw #1,d3")
    a("\tjra Lsg_loop")
    a("Lsg_up:")                                        # answer = upper
    a("\tmovel d6,d7")
    a("\tjra Lsg_rs")
    a("Lsg_nup:")                                       # answer = !upper
    a("\tmoveq #1,d7")
    a("\tsubl d6,d7")
    a("Lsg_rs:")                                        # the lifted pieces back, last first
    a("\tlea sp@(64),a0")
    a("Lsg_rl:")
    a("\tcmpl a0,a5")
    a("\tjeq Lsg_rd")
    a("\tmovel a5@-,d0")
    a("\tmovel a5@-,d1")
    a("\tmovel d0,a3@(0,d1:l:4)")
    a("\tjra Lsg_rl")
    a("Lsg_rd:")
    a("\tmovel d7,d0")
    a("\tjra Lsg_ret")
    a("Lsg_no:")
    a("\tmoveq #0,d0")
    a("\tjra Lsg_ret")
    a("Lsg_yes:")
    a("\tmoveq #1,d0")
    a("Lsg_ret:")
    a("\tlea sp@(%d),sp" % FRAME)
    a("\tmoveml sp@+,%s" % RESTORE)
    a("\trts")
    text = "\n".join(L) + "\n"
    if T68000:
        # the board in a4 and the rays in a2, as the convention has it; around each call of
        # the attacker scan the side is pushed, 'to' and the rays (a2 after the exchange) restored
        text = swap_regs(text, [("a2", "a4")])
    return text


def attacked68k():
    """int attacked_68k(const Board *b, int s, int by): board.c attacked_c(), a pure boolean:
    is s attacked by a piece of side 'by'. The tests run in the C's order."""
    L = []
    a = L.append
    a("| attacked_68k(b, s, by): board.c attacked_c(), the same answer for every board, square")
    a("| and side. Generated by m68k/gen/gen_asm68k.py; do not edit.")
    a("| a0 cell of s, a1 ray cell; d2 pawn, knight, king, then queen code; d3 bishop, d1 rook")
    a("| code; d0 a cell.")
    a("\t.text")
    a("\t.align 1")
    a("\t.globl _attacked_68k")
    a("_attacked_68k:")
    a("\tmovel d2,sp@-")
    a("\tmovel d3,sp@-")
    a("\tmovel sp@(12),a0")
    a("\tmovel sp@(16),d0")
    a("\tlea a0@(%d,d0:l:4),a0" % LAYOUT["B_SQ"])
    a("\tmovel sp@(20),d1")
    a("\tasll #3,d1")
    a("\tmoveq #1,d2")
    a("\taddl d1,d2")                                   # pawn of 'by'
    a("\ttstl d1")
    a("\tjne Lat_pb")
    a(("\tcmpb a0@(%d),d2" % (4 * -15 + 3)) if T68000 else ("\tcmpl a0@(%d),d2" % (4 * -15)))
    a("\tjeq Lat_yes")
    a(("\tcmpb a0@(%d),d2" % (4 * -17 + 3)) if T68000 else ("\tcmpl a0@(%d),d2" % (4 * -17)))
    a("\tjeq Lat_yes")
    a("\tjra Lat_kn")
    a("Lat_pb:")
    a(("\tcmpb a0@(%d),d2" % (4 * 15 + 3)) if T68000 else ("\tcmpl a0@(%d),d2" % (4 * 15)))
    a("\tjeq Lat_yes")
    a(("\tcmpb a0@(%d),d2" % (4 * 17 + 3)) if T68000 else ("\tcmpl a0@(%d),d2" % (4 * 17)))
    a("\tjeq Lat_yes")
    a("Lat_kn:")
    a("\taddql #1,d2")                                  # knight
    for st in KNIGHT:
        a(("\tcmpb a0@(%d),d2" % (4 * st + 3)) if T68000 else ("\tcmpl a0@(%d),d2" % (4 * st)))
        a("\tjeq Lat_yes")
    a("\taddql #4,d2")                                  # king
    for st in KING:
        a(("\tcmpb a0@(%d),d2" % (4 * st + 3)) if T68000 else ("\tcmpl a0@(%d),d2" % (4 * st)))
        a("\tjeq Lat_yes")
    a("\tsubql #1,d2")                                  # queen
    a("\tmoveq #3,d3")
    a("\taddl d1,d3")                                   # bishop
    a("\taddql #4,d1")                                  # rook (d1 = by*8 no longer needed)
    for i in range(4):
        for kind, d in (("d", BISHOP[i]), ("o", ROOK[i])):
            walk, nxt = "Lat_%s%dw" % (kind, i), "Lat_%s%d" % (kind, i)
            a("\tmovel a0,a1")
            a(walk + ":")
            a(("\tlea a1@(%d),a1" % (4 * d)) if T68000 else ("\taddaw #%d,a1" % (4 * d)))
            a("\tmovel a1@,d0")
            a("\tjeq %s" % walk)
            a("\tcmpl d2,d0")
            a("\tjeq Lat_yes")
            if kind == "d":
                a("\tcmpl d3,d0")
                a("\tjeq Lat_yes")
            else:
                a("\tcmpl d1,d0")
                a("\tjeq Lat_yes")
            a(nxt + ":")
    a("\tmoveq #0,d0")
    a("\tmovel sp@+,d3")
    a("\tmovel sp@+,d2")
    a("\trts")
    a("Lat_yes:")
    a("\tmoveq #1,d0")
    a("\tmovel sp@+,d3")
    a("\tmovel sp@+,d2")
    a("\trts")
    return "\n".join(L) + "\n"


def giveschk():
    """int gives_check_68k(Board *b, u32 m): movegen.c gives_check_c() for every move but
    castling and en passant (those jump to the C, which makes and unmakes them)."""
    L = []
    a = L.append
    F_SPECIAL = (4 << 17) | (2 << 17)
    a("| gives_check_68k(b, m): movegen.c gives_check_c(); castling and en passant jump to the C.")
    a("| Generated by m68k/gen/gen_asm68k.py; do not edit.")
    a("| a0 squares, a1 dir_between + 119, a2 ray cell; d1 from, d2 to, d3 enemy king square,")
    a("| d4 kind, d5 side to move, d6 step, d7 scratch.")
    a("\t.text")
    a("\t.align 1")
    a("\t.globl _gives_check_68k")
    a("_gives_check_68k:")
    a("\tmovel sp@(8),d0")
    a("\tandl #%d,d0" % F_SPECIAL)
    a("\tjne _gives_check_c")
    # d2-d7, a2: 7 registers; the 68000 form also saves a3, its spare (to68000.py)
    save, restore, nsave = ("#0x3f30", "#0x0cfc", 8) if T68000 else ("#0x3f20", "#0x04fc", 7)
    a("\tmoveml %s,sp@-" % save)
    a("\tmovel sp@(%d),a0" % (4 + 4 * nsave))
    a("\tmovel sp@(%d),d0" % (8 + 4 * nsave))
    a("\tmovel a0@(%d),d5" % LAYOUT["B_SIDE"])
    a("\tmovel d5,d3")
    a("\teorw #1,d3")
    if T68000:                                          # a2 is free until the walk back
        a("\tlea a0@(%d),a2" % LAYOUT["B_KING"])
        a("\tmovel a2@(0,d3:l:4),d3")
    else:
        a("\tmovel a0@(%d,d3:l:4),d3" % LAYOUT["B_KING"])
    a("\tlea a0@(%d),a0" % LAYOUT["B_SQ"])
    a("\tlea _dir_between+119,a1")
    a("\tmoveq #127,d1")
    a("\tandl d0,d1")
    a("\tmovel d0,d2")
    a("\tlsrl #7,d2")
    a("\tmoveq #127,d7")
    a("\tandl d7,d2")
    a("\tmovel d0,d4")                                  # kind: the promotion, else the mover
    a("\tmoveq #14,d7")
    a("\tlsrl d7,d4")
    a("\tmoveq #7,d7")
    a("\tandl d7,d4")
    a("\tjne Lgk_kind")
    a("\tmovel a0@(0,d1:l:4),d4")
    a("\tandl d7,d4")
    a("Lgk_kind:")
    a("\tmovel d3,d0")
    a("\tsubl d2,d0")                                   # diff = ksq - to
    a(("\tcmpw #" if T68000 else "\tcmpl #") + "1,d4")
    a("\tjne Lgk_kn")
    a("\ttstl d5")
    a("\tjne Lgk_pb")
    a(("\tcmpw #" if T68000 else "\tcmpl #") + "15,d0")
    a("\tjeq Lgk_yes")
    a(("\tcmpw #" if T68000 else "\tcmpl #") + "17,d0")
    a("\tjeq Lgk_yes")
    a("\tjra Lgk_disc")
    a("Lgk_pb:")
    a(("\tcmpw #" if T68000 else "\tcmpl #") + "-15,d0")
    a("\tjeq Lgk_yes")
    a(("\tcmpw #" if T68000 else "\tcmpl #") + "-17,d0")
    a("\tjeq Lgk_yes")
    a("\tjra Lgk_disc")
    a("Lgk_kn:")
    a(("\tcmpw #" if T68000 else "\tcmpl #") + "2,d4")
    a("\tjne Lgk_sl")
    for st in KNIGHT:
        a(("\tcmpw #" if T68000 else "\tcmpl #") + "%d,d0" % st)
        a("\tjeq Lgk_yes")
    a("\tjra Lgk_disc")
    a("Lgk_sl:")
    a(("\tcmpw #" if T68000 else "\tcmpl #") + "6,d4")
    a("\tjeq Lgk_disc")                                 # a king gives no direct check
    a("\tmoveb a1@(0,d0:l),d6")
    a("\textbl d6")
    a("\tjeq Lgk_disc")
    a(("\tcmpw #" if T68000 else "\tcmpl #") + "5,d4")
    a("\tjeq Lgk_walk")                                 # a queen moves on every line
    diag_test(a, "d6", "Lgk_sdiag")
    a(("\tcmpw #" if T68000 else "\tcmpl #") + "4,d4")                                   # a line: only a rook
    a("\tjeq Lgk_walk")
    a("\tjra Lgk_disc")
    a("Lgk_sdiag:")
    a(("\tcmpw #" if T68000 else "\tcmpl #") + "3,d4")                                   # a diagonal: only a bishop
    a("\tjne Lgk_disc")
    a("Lgk_walk:")                                      # t = to + d .. ksq: empty or 'from'
    a("\tmovel d2,d0")
    a("Lgk_wl:")
    a("\taddl d6,d0")
    a("\tcmpl d3,d0")
    a("\tjeq Lgk_yes")
    a("\ttstl a0@(0,d0:l:4)")
    a("\tjeq Lgk_wl")
    a("\tcmpl d1,d0")
    a("\tjeq Lgk_wl")
    a("Lgk_disc:")                                      # discovered check through 'from'
    a("\tmovel d3,d0")
    a("\tsubl d1,d0")
    a("\tmoveb a1@(0,d0:l),d6")
    a("\textbl d6")
    a("\tjeq Lgk_no")
    a("\tmovel d3,d0")
    a("\tsubl d2,d0")
    a("\tmoveb a1@(0,d0:l),d7")
    a("\textbl d7")
    a("\tcmpl d6,d7")
    a("\tjeq Lgk_no")                                   # 'to' stays on the line
    a("\tmovel d1,d0")
    a("Lgk_dl:")
    a("\taddl d6,d0")
    a("\tcmpl d3,d0")
    a("\tjeq Lgk_back")
    a("\ttstl a0@(0,d0:l:4)")
    a("\tjeq Lgk_dl")
    a("\tjra Lgk_no")                                   # something between 'from' and the king
    a("Lgk_back:")
    a("\tlea a0@(0,d1:l:4),a2")
    a("\tmovel d6,d7")
    a("\tasll #2,d7")
    a("Lgk_bl:")
    a("\tsubal d7,a2")
    a("\tmovel a2@,d0")
    a("\tjeq Lgk_bl")
    a("\tmovel d0,d7")                                  # the piece behind: ours?
    a("\tasrl #3,d7")
    a("\tcmpl d5,d7")
    a("\tjne Lgk_no")
    a("\tandl #7,d0")
    a(("\tcmpw #" if T68000 else "\tcmpl #") + "5,d0")
    a("\tjeq Lgk_yes")
    diag_test(a, "d6", "Lgk_bdiag")
    a(("\tcmpw #" if T68000 else "\tcmpl #") + "4,d0")
    a("\tjeq Lgk_yes")
    a("\tjra Lgk_no")
    a("Lgk_bdiag:")
    a(("\tcmpw #" if T68000 else "\tcmpl #") + "3,d0")
    a("\tjeq Lgk_yes")
    a("Lgk_no:")
    a("\tmoveq #0,d0")
    a("\tmoveml sp@+,%s" % restore)
    a("\trts")
    a("Lgk_yes:")
    a("\tmoveq #1,d0")
    a("\tmoveml sp@+,%s" % restore)
    a("\trts")
    return "\n".join(L) + "\n"


def pawnfill():
    """void pawn_fill_68k(const Board *b, PawnEntry *e): eval.c pawn_fill_c(), the pawn
    structure of the board into a pawn-table entry, field for field the C's: the pawn terms
    (doubled, isolated, passed by relative rank) as White minus Black, the files with pawns, the
    passed pawns' squares, the key. Written with 68000 instructions only (17 Dec 2026, the first
    routine of the 68000 baseline), so both sets carry the same code. The C's two int arrays per
    side are bytes here: counts and ranks below 9. Each side's loops are written out, so the
    relative rank and the table offsets are constants."""
    L = []
    a = L.append
    SQ, PL, PC, PK = LAYOUT["B_SQ"], LAYOUT["B_PLIST"], LAYOUT["B_PCOUNT"], LAYOUT["B_PKEY"]
    a("| pawn_fill_68k(b, e): eval.c pawn_fill_c(), the same entry for every board. Generated by")
    a("| m68k/gen/gen_asm68k.py; do not edit.")
    a("| a0 squares, a1 the entry, a2 piece list, a3 the weights W, a4 the locals: pawns per file")
    a("| at c*10+f+1 (bytes 0-19), the rearmost pawn rank of each, relative, at 20+c*10+f+1 (8: none);")
    a("| a5 the board; d1 square, d2 file (+1 in the second pass), d3 rank, d4/d5 the side sums")
    a("| mg/eg, d6 relative rank, d7 pieces left - 1; d0 scratch.")
    a("\t.text")
    a("\t.align 1")
    a("\t.globl _pawn_fill_68k")
    a("_pawn_fill_68k:")
    a("\tmoveml %s,sp@-" % SAVE)
    a("\tmovel sp@(%d),a5" % (4 + 4 * NSAVE))
    a("\tmovel sp@(%d),a1" % (8 + 4 * NSAVE))
    a("\tlea sp@(-40),sp")
    a("\tmovel sp,a4")
    a("\tmoveq #0,d0")
    for k in range(0, 20, 4):
        a("\tmovel d0,a4@(%d)" % k)
    a("\tmovel #0x08080808,d0")
    for k in range(20, 40, 4):
        a("\tmovel d0,a4@(%d)" % k)
    a("\tmoveq #0,d0")
    a("\tmovel d0,a1@(%d)" % PE["mg"])
    a("\tmovel d0,a1@(%d)" % PE["eg"])
    a("\tmovew d0,a1@(%d)" % PE["files"])          # files[0], files[1]
    a("\tmoveb d0,a1@(%d)" % PE["npass"])
    a("\tmoveb d0,a1@(%d)" % (PE["npass"] + 1))
    a("\tlea a5@(%d),a0" % SQ)
    a("\tlea _W,a3")

    def pawn_or_next(c, nxt):
        """d1 = the next square of the list; on to nxt unless a pawn stands there."""
        a("\tmovel a2@+,d1")
        a("\tmovel d1,d0")
        a("\taddl d0,d0")
        a("\taddl d0,d0")
        a("\tmovel a0@(0,d0:l),d0")
        a("\tandw #7,d0")
        a("\tcmpw #1,d0")
        a("\tjne %s" % nxt)

    def rank_and_rel(c):
        a("\tmovel d1,d3")
        a("\tasrl #4,d3")                               # rank
        if c == 0:
            a("\tmovel d3,d6")
        else:
            a("\tmoveq #7,d6")
            a("\tsubl d3,d6")                           # 7 - rank

    # First pass: pawns per file, the rearmost pawn per file, the files with pawns.
    for c in (0, 1):
        a("\tmovel a5@(%d),d7" % (PC + 4 * c))
        a("\tlea a5@(%d),a2" % (PL + 64 * c))
        a("\tsubql #1,d7")
        a("\tjmi Lpf_a%d_done" % c)
        a("Lpf_a%d:" % c)
        pawn_or_next(c, "Lpf_a%d_next" % c)
        a("\tmoveq #7,d2")
        a("\tandl d1,d2")                               # file
        rank_and_rel(c)
        a("\taddqb #1,a4@(%d,d2:l)" % (c * 10 + 1))
        a("\tcmpb a4@(%d,d2:l),d6" % (20 + c * 10 + 1))
        a("\tjge Lpf_a%d_rear" % c)
        a("\tmoveb d6,a4@(%d,d2:l)" % (20 + c * 10 + 1))
        a("Lpf_a%d_rear:" % c)
        a("\tbset d2,a1@(%d)" % (PE["files"] + c))
        a("Lpf_a%d_next:" % c)
        a("\tdbra d7,Lpf_a%d" % c)
        a("Lpf_a%d_done:" % c)

    # Second pass: each pawn's terms, summed per side; a passed pawn's square noted.
    for c in (0, 1):
        o = c ^ 1
        a("\tmoveq #0,d4")
        a("\tmoveq #0,d5")
        a("\tmovel a5@(%d),d7" % (PC + 4 * c))
        a("\tlea a5@(%d),a2" % (PL + 64 * c))
        a("\tsubql #1,d7")
        a("\tjmi Lpf_b%d_done" % c)
        a("Lpf_b%d:" % c)
        pawn_or_next(c, "Lpf_b%d_next" % c)
        a("\tmoveq #7,d2")
        a("\tandl d1,d2")
        a("\taddql #1,d2")                              # file + 1
        rank_and_rel(c)
        # doubled: more than one pawn on the file, and not the rearmost of them
        a("\tcmpb #1,a4@(%d,d2:l)" % (c * 10))
        a("\tjls Lpf_b%d_single" % c)
        a("\tcmpb a4@(%d,d2:l),d6" % (20 + c * 10))
        a("\tjeq Lpf_b%d_single" % c)
        a("\tsubl a3@(%d),d4" % W_OFF["doubled_mg"])
        a("\tsubl a3@(%d),d5" % W_OFF["doubled_eg"])
        a("Lpf_b%d_single:" % c)
        # isolated: no own pawn on either neighbouring file
        a("\ttstb a4@(%d,d2:l)" % (c * 10 - 1))
        a("\tjne Lpf_b%d_linked" % c)
        a("\ttstb a4@(%d,d2:l)" % (c * 10 + 1))
        a("\tjne Lpf_b%d_linked" % c)
        a("\tsubl a3@(%d),d4" % W_OFF["isolated_mg"])
        a("\tsubl a3@(%d),d5" % W_OFF["isolated_eg"])
        a("Lpf_b%d_linked:" % c)
        # passed: on this file and the two beside it, no enemy pawn whose rearmost rank lies
        # ahead (for White: 7 - ro > rank, i.e. ro + rank < 7; for Black: ro < rank)
        for k in (-1, 0, 1):
            a("\tmoveb a4@(%d,d2:l),d0" % (20 + o * 10 + k))
            a("\tcmpb #8,d0")
            a("\tjge Lpf_b%d_f%d" % (c, k + 1))
            if c == 0:
                a("\taddb d3,d0")
                a("\tcmpb #7,d0")
                a("\tjlt Lpf_b%d_next" % c)
            else:
                a("\tcmpb d3,d0")
                a("\tjlt Lpf_b%d_next" % c)
            a("Lpf_b%d_f%d:" % (c, k + 1))
        a("\tmovel d6,d0")
        a("\taddl d0,d0")
        a("\taddl d0,d0")
        a("\taddl a3@(%d,d0:l),d4" % W_OFF["passed_mg"])
        a("\taddl a3@(%d,d0:l),d5" % W_OFF["passed_eg"])
        a("\tmoveq #0,d0")
        a("\tmoveb a1@(%d),d0" % (PE["npass"] + c))
        a("\tcmpb #8,d0")
        a("\tjcc Lpf_b%d_next" % c)
        a("\tmoveb d1,a1@(%d,d0:l)" % (PE["passer"] + 8 * c))
        a("\taddqb #1,a1@(%d)" % (PE["npass"] + c))
        a("Lpf_b%d_next:" % c)
        a("\tdbra d7,Lpf_b%d" % c)
        a("Lpf_b%d_done:" % c)
        op = "addl" if c == 0 else "subl"
        a("\t%s d4,a1@(%d)" % (op, PE["mg"]))
        a("\t%s d5,a1@(%d)" % (op, PE["eg"]))

    a("\tmovel a5@(%d),a1@(%d)" % (PK, PE["lo"]))
    a("\tmovel a5@(%d),a1@(%d)" % (PK + 4, PE["hi"]))
    a("\tmoveb #1,a1@(%d)" % PE["used"])
    a("\tlea sp@(40),sp")
    a("\tmoveml sp@+,%s" % RESTORE)
    a("\trts")
    return "\n".join(L) + "\n"


def checkinfo68k():
    """void check_info_68k(const Board *b, CheckInfo *ci): movegen.c check_info_c(), the checks
    and pins of the side to move, field for field and in the C's order (17 Dec 2026): the pawn
    and knight contacts in the C's step order, then the enemy sliders in piece-list order, each
    asked first whether it stands on a line through the king (dir_between[]) that it moves along,
    then walked from the king; 'checker' is the last checker found, as in the C, and is written
    only when there is one. Written with 68000 instructions, so both sets carry the same code;
    each side to move has its own copy, so that the piece codes and the colour test are
    constants. Cells are compared on their low byte (piece codes below 32)."""
    Lo = LAYOUT
    L = []
    a = L.append
    a("| check_info_68k(b, ci): movegen.c check_info_c(), the same CheckInfo for every board.")
    a("| Generated by m68k/gen/gen_asm68k.py; do not edit.")
    a("| a0 the cell of the king, a1 ci, a2 the enemy piece list, a3 squares, a4 the ray walk, a5")
    a("| dir_between + 119, a6 the cell of the slider; d2 the square of the king, d3 checkers, d4 pins,")
    a("| d5 the own piece between (its cell), d6 pieces left - 1, d7 the unit step; d0 d1 scratch.")
    a("\t.text")
    a("\t.align 1")
    a("\t.globl _check_info_68k")
    a("_check_info_68k:")
    a("\tmoveml %s,sp@-" % SAVE)
    a("\tmovel sp@(%d),a4" % (4 + 4 * NSAVE))
    a("\tmovel sp@(%d),a1" % (8 + 4 * NSAVE))
    a("\tlea a4@(%d),a3" % Lo["B_SQ"])
    a("\tlea _dir_between+119,a5")
    a("\tmoveq #0,d3")
    a("\tmoveq #0,d4")
    a("\ttstb a4@(%d)" % (Lo["B_SIDE"] + 3))
    a("\tjne Lci1")
    for us in (0, 1):
        t = "Lci%d" % us
        them = 1 - us
        if us:
            a("%s:" % t)
        a("\tmovel a4@(%d),d2" % (Lo["B_KING"] + 4 * us))
        a("\tmovel a4@(%d),d6" % (Lo["B_PCOUNT"] + 4 * them))
        a("\tlea a4@(%d),a2" % (Lo["B_PLIST"] + 64 * them))
        a("\tmovel d2,d0")
        a("\taddw d0,d0")
        a("\taddw d0,d0")
        a("\tlea a3@(0,d0:l),a0")
        # contact checks: the enemy pawns, then the knights, in the C's order
        contacts = [(them * 8 + 1, st) for st in ((15, 17) if us == 0 else (-15, -17))]
        contacts += [(them * 8 + 2, st) for st in KNIGHT]
        code = None
        for i, (piece, st) in enumerate(contacts):
            if piece != code:
                a("\tmoveq #%d,d0" % piece)
                code = piece
            a("\tcmpb a0@(%d),d0" % (4 * st + 3))
            a("\tjne %s_c%d" % (t, i))
            a("\taddql #1,d3")
            a("\tmoveq #%d,d1" % st)
            a("\taddl d2,d1")
            a("\tmovel d1,a1@(%d)" % CI["checker"])
            a("%s_c%d:" % (t, i))
        # the enemy sliders
        a("\tsubql #1,d6")
        a("%s_loop:" % t)
        a("\tmovel a2@+,d1")                             # s
        a("\tmovel d1,d0")
        a("\taddw d0,d0")
        a("\taddw d0,d0")
        a("\tlea a3@(0,d0:l),a6")
        a("\tmoveb a6@(3),d0")
        a("\tandw #7,d0")
        a("\tsubql #3,d0")                               # bishop 0, rook 1, queen 2
        a("\tcmpw #2,d0")
        a("\tjhi %s_next" % t)
        a("\tsubl d2,d1")
        a("\tmoveb a5@(0,d1:l),d7")                      # the unit step from the king to s
        a("\tjeq %s_next" % t)                           # on no line through the king
        a("\textw d7")
        a("\textl d7")
        a("\tcmpw #2,d0")
        a("\tjeq %s_walk" % t)                           # a queen moves along every line
        a("\tbtst #0,d7")
        a("\tjeq %s_line" % t)                           # +-16
        a("\tcmpw #1,d7")
        a("\tjeq %s_line" % t)
        a("\tcmpw #-1,d7")
        a("\tjeq %s_line" % t)
        a("\ttstw d0")                                   # a diagonal: only a bishop's
        a("\tjne %s_next" % t)
        a("\tjra %s_walk" % t)
        a("%s_line:" % t)
        a("\ttstw d0")                                   # a rank or file: not a bishop's
        a("\tjeq %s_next" % t)
        a("%s_walk:" % t)
        a("\tmovel d7,d1")
        a("\taddl d1,d1")
        a("\taddl d1,d1")
        a("\tmovel a0,a4")
        a("\tmoveq #0,d5")
        a("%s_w:" % t)
        a("\taddal d1,a4")
        a("\tcmpal a6,a4")
        a("\tjeq %s_at" % t)
        a("\tmoveb a4@(3),d0")
        a("\tjeq %s_w" % t)
        a("\ttstl d5")
        a("\tjne %s_next" % t)                           # a second piece between
        a("\tbtst #3,d0")
        a("\t%s %s_next" % ("jne" if us == 0 else "jeq", t))   # an enemy piece between
        a("\tmovel a4,d5")
        a("\tjra %s_w" % t)
        a("%s_at:" % t)
        a("\ttstl d5")
        a("\tjne %s_pin" % t)
        a("\taddql #1,d3")                               # nothing between: a check
        a("\tmovel a2@(-4),a1@(%d)" % CI["checker"])
        a("\tjra %s_next" % t)
        a("%s_pin:" % t)
        a("\tsubl a3,d5")                                # one own piece between: a pin
        a("\tasrl #2,d5")
        a("\tmovel d4,d0")
        a("\taddw d0,d0")
        a("\taddw d0,d0")
        a("\tmovel d5,a1@(%d,d0:l)" % CI["pin_sq"])
        a("\tmovel d7,a1@(%d,d0:l)" % CI["pin_dir"])
        a("\taddql #1,d4")
        a("%s_next:" % t)
        a("\tdbra d6,%s_loop" % t)
        if us == 0:
            a("\tjra Lci_out")
    a("Lci_out:")
    a("\tmovel d3,a1@(%d)" % CI["checkers"])
    a("\tmovel d4,a1@(%d)" % CI["npins"])
    a("\tmoveml sp@+,%s" % RESTORE)
    a("\trts")
    return "\n".join(L) + "\n"


def legalnic68k():
    """int legal_not_in_check_68k(Board *b, u32 m): movegen.c legal_not_in_check_c(), the
    legality of a pseudo-legal move of a side that is not in check (17 Dec 2026): a king move by
    the attack test on its destination with the king lifted (attacked_68k, by the C convention),
    en passant by legal_by_make() (the C), any other move by its pin: the moving piece is pinned
    exactly when it stands on a line from its king with nothing between, the move leaves that
    line, and the first piece beyond it is an enemy slider that moves along the line. A register
    entry, _legal_not_in_check_68k_r (docs/ABI.md: a4 the board, a3 its squares, d0 the move; the
    answer in d0; it changes d0-d3 and a0-a2 only), which the 68000 quiescence calls, and a C
    entry that calls it. 68000 instructions, so both sets carry the same code."""
    Lo = LAYOUT
    L = []
    a = L.append
    a("| legal_not_in_check_68k(b, m): movegen.c legal_not_in_check_c(), the same answer for every")
    a("| board and move of a side not in check. Generated by m68k/gen/gen_asm68k.py; do not edit.")
    a("| Register entry: a4 the board, a3 its squares, d0 the move; the answer in d0. d2 the square")
    a("| of the king, then the unit step; d3 from; d1 the step, then 4 x the step; a0 dir_between + 119,")
    a("| a1 the ray walk, a2 the cell of from.")
    a("\t.text")
    a("\t.align 1")
    a("\t.globl _legal_not_in_check_68k_r")
    a("| the register entry")
    a("_legal_not_in_check_68k_r:")
    a("\ttstb a4@(%d)" % (Lo["B_SIDE"] + 3))
    a("\tjne Lln1")
    for us in (0, 1):
        t = "Lln%d" % us
        them = 1 - us
        if us:
            a("%s:" % t)
        a("\tmovel a4@(%d),d2" % (Lo["B_KING"] + 4 * us))
        a("\tmoveq #127,d3")
        a("\tandl d0,d3")                                # from
        a("\tcmpl d2,d3")
        a("\tjeq %s_king" % t)
        a("\tbtst #18,d0")                               # F_EP << 17
        a("\tjne Lln_ep")
        a("\tlea _dir_between+119,a0")
        a("\tmovel d3,d1")
        a("\tsubl d2,d1")
        a("\tmoveb a0@(0,d1:l),d1")                      # the step from the king to 'from'
        a("\tjeq Lln_yes")                               # on no line from the king
        a("\tlsrl #7,d0")
        a("\tandl #127,d0")                              # to
        a("\tsubl d2,d0")
        a("\tcmpb a0@(0,d0:l),d1")
        a("\tjeq Lln_yes")                               # staying on the line
        a("\taddl d2,d2")
        a("\taddl d2,d2")
        a("\tlea a3@(0,d2:l),a1")                        # the king's cell
        a("\taddl d3,d3")
        a("\taddl d3,d3")
        a("\tlea a3@(0,d3:l),a2")                        # the cell of 'from'
        a("\textw d1")
        a("\textl d1")
        a("\tmovel d1,d2")
        a("\taddl d1,d1")
        a("\taddl d1,d1")
        a("%s_w1:" % t)
        a("\taddal d1,a1")
        a("\tcmpal a2,a1")
        a("\tjeq %s_w2" % t)
        a("\ttstb a1@(3)")
        a("\tjeq %s_w1" % t)
        a("\tjra Lln_yes")                               # something between: no pin
        a("%s_w2:" % t)
        a("\taddal d1,a1")
        a("\tmoveb a1@(3),d0")
        a("\tjeq %s_w2" % t)                             # the first piece beyond 'from'
        if us == 0:                                      # not an enemy piece (black 9-14)?
            a("\tcmpb #9,d0")
            a("\tjcs Lln_yes")
            a("\tcmpb #14,d0")
            a("\tjhi Lln_yes")
        else:                                            # (white 1-6; the margin is 23)
            a("\tcmpb #6,d0")
            a("\tjhi Lln_yes")
        a("\tjra Lln_kind")
        a("%s_king:" % t)
        a("\tlsrl #7,d0")
        a("\tandl #127,d0")                              # to
        a("\tmovel d2,d1")
        a("\taddl d1,d1")
        a("\taddl d1,d1")
        a("\tclrl a3@(0,d1:l)")                          # the king lifted
        a("\tmoveq #%d,d1" % them)
        a("\tmovel d1,sp@-")
        a("\tmovel d0,sp@-")
        a("\tmovel a4,sp@-")
        a("\tjbsr _attacked_68k")
        a("\tlea sp@(12),sp")
        a("\taddl d2,d2")
        a("\taddl d2,d2")
        a("\tmoveq #%d,d1" % (us * 8 + 6))
        a("\tmovel d1,a3@(0,d2:l)")                      # and put back
        a("\ttstl d0")
        a("\tjne Lln_no")
        a("\tjra Lln_yes")
    a("Lln_kind:")                                       # an enemy piece: a slider of the line?
    a("\tandw #7,d0")
    a("\tcmpw #5,d0")
    a("\tjeq Lln_no")                                    # a queen
    a("\tbtst #0,d2")
    a("\tjeq Lln_line")
    a("\tcmpw #1,d2")
    a("\tjeq Lln_line")
    a("\tcmpw #-1,d2")
    a("\tjeq Lln_line")
    a("\tcmpw #3,d0")                                    # a diagonal: a bishop pins
    a("\tjeq Lln_no")
    a("\tjra Lln_yes")
    a("Lln_line:")
    a("\tcmpw #4,d0")                                    # a rank or file: a rook pins
    a("\tjeq Lln_no")
    a("Lln_yes:")
    a("\tmoveq #1,d0")
    a("\trts")
    a("Lln_no:")
    a("\tmoveq #0,d0")
    a("\trts")
    a("Lln_ep:")
    a("\tmovel d0,sp@-")
    a("\tmovel a4,sp@-")
    a("\tjbsr _legal_by_make")
    a("\taddql #8,sp")
    a("\trts")
    # (no apostrophe: the C preprocessor NeXT cc runs over .s files)
    entry = c_entry("legal_not_in_check_68k", ("a4", "d0")).replace("convention's", "convention")
    return "\n".join(L) + "\n" + entry


def legalfilt68k():
    """int legal_filter_68k(Board *b, const CheckInfo *ci, const u32 *pseudo, int n, u32 *moves):
    movegen.c legal_filter_c(), the legal moves among n pseudo-legal ones in their order, and
    their count (17 Dec 2026). Not in check: a move is kept without a test unless it is a king
    move, en passant or a move of a pinned piece, which go to legal() (the C). In single check:
    king moves and en passant go to legal(); any other move must take the checker or stand
    between it and the king on the checking line (dir_between[]), and a pinned piece must stay
    on its pin line. In double check only king moves, by legal(). 68000 instructions, so both
    sets carry the same code."""
    Lo = LAYOUT
    L = []
    a = L.append

    def legal_call(no, yes):
        a("\tmovel d5,sp@-")
        a("\tmovel a5,sp@-")
        a("\tmovel a4,sp@-")
        a("\tjbsr _legal")
        a("\tlea sp@(12),sp")
        a("\ttstl d0")
        a("\tjeq %s" % no)
        a("\tjra %s" % yes)

    def king_first(tag, no, yes):
        """Llf_king (native000.kingpass()) decides what it can of the king's moves; the others go on to legal()."""
        a("\tcmpl d6,d4")
        a("\tjne Llf_%sold" % tag)
        a("\tjbsr Llf_king")
        a("\tjgt %s" % no)
        a("\tjeq %s" % yes)
        a("Llf_%sold:" % tag)

    a("| legal_filter_68k(b, ci, pseudo, n, moves): movegen.c legal_filter_c(), the same list for")
    a("| every board. Generated by m68k/gen/gen_asm68k.py; do not edit.")
    a("| a2 the pseudo-legal moves, a3 where the legal ones go, a4 the board, a5 ci, a6")
    a("| dir_between + 119; d2 the checker, d3 the checking line, d4 from, d5 the move, d6 the")
    a("| square of the king, d7 moves left - 1; d0 d1 a0 scratch (and changed by legal()).")
    a("\t.text")
    a("\t.align 1")
    a("\t.globl _legal_filter_68k")
    a("_legal_filter_68k:")
    a("\tmoveml %s,sp@-" % SAVE)
    arg = 4 + 4 * NSAVE
    a("\tmovel sp@(%d),a4" % arg)
    a("\tmovel sp@(%d),a5" % (arg + 4))
    a("\tmovel sp@(%d),a2" % (arg + 8))
    a("\tmovel sp@(%d),d7" % (arg + 12))
    a("\tmovel sp@(%d),a3" % (arg + 16))
    a("\tmovel a4@(%d),d6" % Lo["B_KING"])
    a("\ttstb a4@(%d)" % (Lo["B_SIDE"] + 3))
    a("\tjeq Llf_k")
    a("\tmovel a4@(%d),d6" % (Lo["B_KING"] + 4))
    a("Llf_k:")
    a("\tsubql #1,d7")
    a("\tjmi Llf_out")
    a("\ttstl a5@(%d)" % CI["checkers"])
    a("\tjne Llf_check")
    # not in check
    a("Llf_n:")
    a("\tmovel a2@+,d5")
    a("\tmoveq #127,d4")
    a("\tandl d5,d4")                                    # from
    a("\tcmpl d6,d4")
    a("\tjeq Llf_ntest")                                 # a king move
    a("\tbtst #18,d5")
    a("\tjne Llf_ntest")                                 # en passant
    a("\tmovel a5@(%d),d0" % CI["npins"])
    a("\tjeq Llf_nadd")
    a("\tlea a5@(%d),a0" % CI["pin_sq"])
    a("\tsubql #1,d0")
    a("Llf_np:")
    a("\tcmpl a0@+,d4")
    a("\tjeq Llf_ntest")                                 # a pinned piece
    a("\tdbra d0,Llf_np")
    a("Llf_nadd:")
    a("\tmovel d5,a3@+")
    a("Llf_nnext:")
    a("\tdbra d7,Llf_n")
    a("\tjra Llf_out")
    a("Llf_ntest:")
    king_first("n", "Llf_nnext", "Llf_nadd")
    legal_call("Llf_nnext", "Llf_nadd")
    # in check
    a("Llf_check:")
    a("\tmoveq #2,d0")
    a("\tcmpl a5@(%d),d0" % CI["checkers"])
    a("\tjle Llf_double")
    a("\tlea _dir_between+119,a6")
    a("\tmovel a5@(%d),d2" % CI["checker"])
    a("\tmovel d2,d0")
    a("\tsubl d6,d0")
    a("\tmoveb a6@(0,d0:l),d3")                          # the line from the king to the checker
    a("Llf_c:")
    a("\tmovel a2@+,d5")
    a("\tmoveq #127,d4")
    a("\tandl d5,d4")                                    # from
    a("\tcmpl d6,d4")
    a("\tjeq Llf_ctest")
    a("\tbtst #18,d5")
    a("\tjne Llf_ctest")
    a("\tmovel d5,d1")
    a("\tlsrl #7,d1")
    a("\tandl #127,d1")                                  # to
    a("\tcmpl d2,d1")
    a("\tjeq Llf_cpin")                                  # takes the checker
    a("\ttstb d3")
    a("\tjeq Llf_cnext")                                 # a contact check: only taking helps
    a("\tmovel d1,d0")
    a("\tsubl d6,d0")
    a("\tcmpb a6@(0,d0:l),d3")
    a("\tjne Llf_cnext")
    a("\tmovel d2,d0")
    a("\tsubl d1,d0")
    a("\tcmpb a6@(0,d0:l),d3")
    a("\tjne Llf_cnext")                                 # not between the checker and the king
    a("Llf_cpin:")
    a("\tmovel a5@(%d),d0" % CI["npins"])
    a("\tjeq Llf_cadd")
    a("\tlea a5@(%d),a0" % CI["pin_sq"])
    a("\tsubql #1,d0")
    a("Llf_cp:")
    a("\tcmpl a0@+,d4")
    a("\tjeq Llf_cpinned")
    a("\tdbra d0,Llf_cp")
    a("Llf_cadd:")
    a("\tmovel d5,a3@+")
    a("Llf_cnext:")
    a("\tdbra d7,Llf_c")
    a("\tjra Llf_out")
    a("Llf_cpinned:")                                    # it must stay on its pin line
    a("\tmovel d1,d0")
    a("\tsubl d6,d0")
    a("\tmoveb a6@(0,d0:l),d0")
    a("\textw d0")
    a("\textl d0")
    a("\tcmpl a0@(%d),d0" % (CI["pin_dir"] - CI["pin_sq"] - 4))
    a("\tjne Llf_cnext")
    a("\tjra Llf_cadd")
    a("Llf_ctest:")
    king_first("c", "Llf_cnext", "Llf_cadd")
    legal_call("Llf_cnext", "Llf_cadd")
    # double check: king moves only
    a("Llf_double:")
    a("\tmovel a2@+,d5")
    a("\tmoveq #127,d4")
    a("\tandl d5,d4")
    a("\tcmpl d6,d4")
    a("\tjeq Llf_dtest")
    a("Llf_dnext:")
    a("\tdbra d7,Llf_double")
    a("\tjra Llf_out")
    a("Llf_dtest:")
    a("\tjbsr Llf_king")
    a("\tjgt Llf_dnext")
    a("\tjeq Llf_dadd")
    legal_call("Llf_dnext", "Llf_dadd")
    a("Llf_dadd:")
    a("\tmovel d5,a3@+")
    a("\tjra Llf_dnext")
    a("Llf_out:")
    a("\tmovel a3,d0")
    a("\tsubl sp@(%d),d0" % (arg + 16))
    a("\tasrl #2,d0")                                    # the count
    a("\tmoveml sp@+,%s" % RESTORE)
    a("\trts")
    import native000
    return "\n".join(L) + "\n" + native000.mit(native000.kingpass())


def giveschk000_r():
    """gives_check_68k for the 68000 with a register entry, _gives_check_68k_r (docs/ABI.md: a4
    the board, d0 the move, the answer in d0), a second copy of the body beside the C entry's, as
    for make and unmake (17 Dec 2026): the search's C calls gives_check more often than the
    quiescence does. The register entry saves d4-d7 and a3 (the translation's spare register),
    loads no arguments and tests the special moves in d0; castling and en passant go to the C by
    the C convention."""
    F_SPECIAL = (4 << 17) | (2 << 17)
    text = giveschk()
    rg = text
    head = ("\tmovel sp@(8),d0\n\tandl #%d,d0\n\tjne _gives_check_c\n\tmoveml #0x3f30,sp@-\n"
            "\tmovel sp@(36),a0\n\tmovel sp@(40),d0\n" % F_SPECIAL)
    assert rg.count(head) == 1
    rg = rg.replace(head, "\tmovel d0,d1\n\tandl #%d,d1\n\tjne Lgr_c\n\tmoveml #0x0f10,sp@-\n"
                          "\tmovel a4,a0\n" % F_SPECIAL)
    assert rg.count("\tmoveml sp@+,#0x0cfc\n") == 2
    rg = rg.replace("\tmoveml sp@+,#0x0cfc\n", "\tmoveml sp@+,#0x08f0\n")
    rg = rg.replace("Lgk_", "Lgr_").replace("_gives_check_68k:", "_gives_check_68k_r:")
    rg = rg.replace("\t.globl _gives_check_68k\n", "\t.globl _gives_check_68k_r\n| the register entry\n")
    rg = "\n".join(l for l in rg.split("\n") if not l.startswith("| ")
                   or l == "| the register entry") + "\n"
    rg = rg.replace("\t.text\n\t.align 1\n", "")
    rg += "Lgr_c:\n\tmovel d0,sp@-\n\tmovel a4,sp@-\n\tjsr _gives_check_c\n\taddql #8,sp\n\trts\n"
    return text + rg


def sortstable68k():
    """void sort_stable_68k(u32 *moves, int *scores, int n): search.c sort_stable_c(), the
    moves and their scores in pick_stable() order: by score, highest first, equal scores in list
    order (17 Dec 2026). A stable sort's result is unique, and this is the C's bottom-up merge
    sort, on a copy of the two lists interleaved as (score, move) records on the stack, so that a
    merge step moves one record by two MOVE.L with postincrement and compares two scores; the
    result is copied back into both lists. 68000 instructions, so both sets carry the same code.
    The stack needs 16 bytes a move (4 KB for the longest list)."""
    L = []
    a = L.append
    a("| sort_stable_68k(moves, scores, n): search.c sort_stable_c(), the same order of both lists.")
    a("| Generated by m68k/gen/gen_asm68k.py; do not edit.")
    a("| a5 the records merged from, a6 those merged into, a0 a1 the two runs, a3 a4 their ends,")
    a("| a2 out; d1 8 x n, d2 moves, d3 scores, d5 the next run (bytes), d6 8 x the run length,")
    a("| d7 n; d0 scratch.")
    a("\t.text")
    a("\t.align 1")
    a("\t.globl _sort_stable_68k")
    a("_sort_stable_68k:")
    a("\tmoveml %s,sp@-" % SAVE)
    arg = 4 + 4 * NSAVE
    a("\tmovel sp@(%d),d2" % arg)
    a("\tmovel sp@(%d),d3" % (arg + 4))
    a("\tmovel sp@(%d),d7" % (arg + 8))
    a("\tmoveq #1,d0")
    a("\tcmpl d0,d7")
    a("\tjle Lss_out")
    a("\tmovel d7,d1")
    a("\tlsll #3,d1")                                    # 8 x n: one list of records
    a("\tsubl d1,sp")
    a("\tsubl d1,sp")
    a("\tmovel d2,a0")
    a("\tmovel d3,a1")
    a("\tmovel sp,a2")
    a("\tmovel d7,d0")
    a("\tsubql #1,d0")
    a("Lss_in:")
    a("\tmovel a1@+,a2@+")
    a("\tmovel a0@+,a2@+")
    a("\tdbra d0,Lss_in")
    a("\tmovel sp,a5")
    a("\tlea sp@(0,d1:l),a6")
    a("\tmoveq #8,d6")
    a("Lss_pass:")
    a("\tmoveq #0,d5")
    a("\tmovel a6,a2")
    a("Lss_run:")
    a("\tlea a5@(0,d5:l),a0")                            # p = lo
    a("\tmovel d5,d0")
    a("\taddl d6,d0")
    a("\tcmpl d1,d0")
    a("\tjle Lss_mid")
    a("\tmovel d1,d0")
    a("Lss_mid:")
    a("\tlea a5@(0,d0:l),a3")                            # mid = min(lo + w, n)
    a("\tmovel a3,a1")                                   # q = mid
    a("\taddl d6,d0")
    a("\tcmpl d1,d0")
    a("\tjle Lss_hi")
    a("\tmovel d1,d0")
    a("Lss_hi:")
    a("\tlea a5@(0,d0:l),a4")                            # hi = min(lo + 2w, n)
    a("\tmovel d0,d5")                                   # the next run starts at hi
    a("\tcmpal a4,a1")
    a("\tjcc Lss_tp")                                    # no right run
    a("Lss_m:")
    a("\tmovel a1@,d0")
    a("\tcmpl a0@,d0")
    a("\tjgt Lss_q")                                     # the right one only if strictly better
    a("\tmovel a0@+,a2@+")
    a("\tmovel a0@+,a2@+")
    a("\tcmpal a3,a0")
    a("\tjcs Lss_m")
    a("\tjra Lss_tq")
    a("Lss_q:")
    a("\tmovel a1@+,a2@+")
    a("\tmovel a1@+,a2@+")
    a("\tcmpal a4,a1")
    a("\tjcs Lss_m")
    a("Lss_tp:")                                         # the rest of the left run
    a("\tcmpal a3,a0")
    a("\tjcc Lss_done")
    a("\tmovel a0@+,a2@+")
    a("\tmovel a0@+,a2@+")
    a("\tjra Lss_tp")
    a("Lss_tq:")                                         # the rest of the right run
    a("\tcmpal a4,a1")
    a("\tjcc Lss_done")
    a("\tmovel a1@+,a2@+")
    a("\tmovel a1@+,a2@+")
    a("\tjra Lss_tq")
    a("Lss_done:")
    a("\tcmpl d1,d5")
    a("\tjcs Lss_run")
    a("\tmovel a5,d0")                                   # the merged list is the next source
    a("\tmovel a6,a5")
    a("\tmovel d0,a6")
    a("\taddl d6,d6")
    a("\tcmpl d1,d6")
    a("\tjcs Lss_pass")
    a("\tmovel d2,a0")
    a("\tmovel d3,a1")
    a("\tmovel d7,d0")
    a("\tsubql #1,d0")
    a("Lss_back:")
    a("\tmovel a5@+,a1@+")
    a("\tmovel a5@+,a0@+")
    a("\tdbra d0,Lss_back")
    a("\taddl d1,sp")
    a("\taddl d1,sp")
    a("Lss_out:")
    a("\tmoveml sp@+,%s" % RESTORE)
    a("\trts")
    return "\n".join(L) + "\n"


def pickcap68k():
    """int pick_captures_68k(Board *b, u32 *moves, int *scores, int n, u32 tt, u32 *aside,
    int *nbad): search.c pick_captures_c(), the capture stage of the move picker (17 Dec 2026):
    of the n legal captures and queen promotions in moves[], in their order, the table move is
    dropped; a promotion without capture keeps S_QPROMO; a capture that cannot lose material (the
    victim worth at least the capturer, no promotion) or that keeps at least 0 by the exchange
    test (see_ge(), the C convention) keeps S_GOODCAP + 16 x victim - attacker (+ 1000 with a
    promotion); the others go to aside[] after its *nbad entries. The kept moves are packed to
    the front of moves[] with their scores; the count of them is returned and *nbad updated.
    68000 instructions, so both sets carry the same code."""
    S_GOODCAP, S_QPROMO = 1000000000, 1500000000
    L = []
    a = L.append
    a("| pick_captures_68k(b, moves, scores, n, tt, aside, nbad): search.c pick_captures_c(), the")
    a("| same lists. Generated by m68k/gen/gen_asm68k.py; do not edit.")
    a("| a2 the kept moves, a3 squares, a4 the board, a5 aside, a6 the moves read; d2 the kept")
    a("| scores, d3 the attacker, d4 the victim, d5 the move, d6 the table move, d7 moves left - 1;")
    a("| d0 d1 a0 a1 scratch (and changed by see_ge()).")
    a("\t.text")
    a("\t.align 1")
    a("\t.globl _pick_captures_68k")
    a("_pick_captures_68k:")
    a("\tmoveml %s,sp@-" % SAVE)
    arg = 4 + 4 * NSAVE
    a("\tmovel sp@(%d),a4" % arg)
    a("\tmovel sp@(%d),a6" % (arg + 4))
    a("\tmovel a6,a2")
    a("\tmovel sp@(%d),d2" % (arg + 8))
    a("\tmovel sp@(%d),d7" % (arg + 12))
    a("\tmovel sp@(%d),d6" % (arg + 16))
    a("\tmovel sp@(%d),a5" % (arg + 20))
    a("\tmovel sp@(%d),a0" % (arg + 24))
    a("\tmovel a0@,d0")
    a("\taddl d0,d0")
    a("\taddl d0,d0")
    a("\taddal d0,a5")                                   # after the *nbad losing captures
    a("\tlea a4@(%d),a3" % LAYOUT["B_SQ"])
    a("\tsubql #1,d7")
    a("\tjmi Lpc_out")
    a("Lpc_loop:")
    a("\tmovel a6@+,d5")
    a("\tcmpl d6,d5")
    a("\tjeq Lpc_next")                                  # the table move: already tried
    a("\tbtst #17,d5")
    a("\tjeq Lpc_qpromo")                                # a promotion without capture
    a("\tmoveq #127,d3")
    a("\tandw d5,d3")
    a("\taddw d3,d3")
    a("\taddw d3,d3")
    a("\tmoveb a3@(3,d3:l),d3")
    a("\tandw #7,d3")                                    # the attacker
    a("\tmoveq #1,d4")
    a("\tbtst #18,d5")
    a("\tjne Lpc_v")                                     # en passant: a pawn
    a("\tmovel d5,d4")
    a("\tandl #0x3f80,d4")
    a("\tlsrw #5,d4")
    a("\tmoveb a3@(3,d4:l),d4")
    a("\tandw #7,d4")                                    # the victim
    a("Lpc_v:")
    a("\tmovel d5,d0")
    a("\tandl #%d,d0" % (7 << 14))
    a("\tjne Lpc_see")                                   # a promotion: the exchange decides
    a("\tlea _piece_value,a0")
    a("\tmovel d4,d0")
    a("\taddw d0,d0")
    a("\taddw d0,d0")
    a("\tmovel d3,d1")
    a("\taddw d1,d1")
    a("\taddw d1,d1")
    a("\tmovel a0@(0,d0:l),d0")
    a("\tcmpl a0@(0,d1:l),d0")
    a("\tjge Lpc_good")                                  # the victim worth at least the capturer
    a("Lpc_see:")
    a("\tclrl sp@-")
    a("\tmovel d5,sp@-")
    a("\tmovel a4,sp@-")
    a("\tjbsr _see_ge")
    a("\tlea sp@(12),sp")
    a("\ttstl d0")
    a("\tjne Lpc_good")
    a("\tmovel d5,a5@+")                                 # a losing capture: aside
    a("\tjra Lpc_next")
    a("Lpc_good:")
    a("\tmovel d5,a2@+")
    a("\tmovel d4,d0")
    a("\tlslw #4,d0")
    a("\tsubw d3,d0")                                    # 16 x victim - attacker, above 0
    a("\tmovel d5,d1")
    a("\tandl #%d,d1" % (7 << 14))
    a("\tjeq Lpc_np")
    a("\taddl #1000,d0")
    a("Lpc_np:")
    a("\taddl #%d,d0" % S_GOODCAP)
    a("\tmovel d2,a0")
    a("\tmovel d0,a0@")
    a("\taddql #4,d2")
    a("\tjra Lpc_next")
    a("Lpc_qpromo:")
    a("\tmovel d5,a2@+")
    a("\tmovel d2,a0")
    a("\tmovel #%d,a0@" % S_QPROMO)
    a("\taddql #4,d2")
    a("Lpc_next:")
    a("\tdbra d7,Lpc_loop")
    a("Lpc_out:")
    a("\tmovel a5,d0")                                   # *nbad from the aside pointer
    a("\tsubl sp@(%d),d0" % (arg + 20))
    a("\tasrl #2,d0")
    a("\tmovel sp@(%d),a0" % (arg + 24))
    a("\tmovel d0,a0@")
    a("\tmovel a2,d0")                                   # the count kept
    a("\tsubl sp@(%d),d0" % (arg + 4))
    a("\tasrl #2,d0")
    a("\tmoveml sp@+,%s" % RESTORE)
    a("\trts")
    return "\n".join(L) + "\n"


def pickquiet68k():
    """int pick_quiets_68k(Board *b, u32 *moves, int *scores, int n, const u32 *tried,
    u32 *aside_top, int *nunder, const int *history): search.c pick_quiets_c(), the quiet stage of
    the move picker (17 Dec 2026): of the n legal moves in moves[], in their order, the
    under-promotions (but the table move) go to aside[] downwards from aside_top, after the
    *nunder there; the quiet moves that are none of tried[0..3] (table move, killers,
    countermove) are packed to the front of moves[] with their history scores
    (history[piece & 15][to], 128 ints a piece); the count kept is returned and *nunder updated.
    No calls; 68000 instructions, so both sets carry the same code."""
    L = []
    a = L.append
    a("| pick_quiets_68k(b, moves, scores, n, tried, aside_top, nunder, history): search.c")
    a("| pick_quiets_c(), the same lists. Generated by m68k/gen/gen_asm68k.py; do not edit.")
    a("| a0 the kept scores, a1 history, a2 the kept moves, a3 squares, a5 the next under-promotion")
    a("| slot, a6 the moves read; d2 the move, d3 moves left - 1, d4-d7 the table move, the killers")
    a("| and the countermove; d0 d1 scratch.")
    a("\t.text")
    a("\t.align 1")
    a("\t.globl _pick_quiets_68k")
    a("_pick_quiets_68k:")
    a("\tmoveml %s,sp@-" % SAVE)
    arg = 4 + 4 * NSAVE
    a("\tmovel sp@(%d),a3" % arg)
    a("\tlea a3@(%d),a3" % LAYOUT["B_SQ"])
    a("\tmovel sp@(%d),a6" % (arg + 4))
    a("\tmovel a6,a2")
    a("\tmovel sp@(%d),a0" % (arg + 8))
    a("\tmovel sp@(%d),d3" % (arg + 12))
    a("\tmovel sp@(%d),a1" % (arg + 16))
    a("\tmovel a1@+,d4")
    a("\tmovel a1@+,d5")
    a("\tmovel a1@+,d6")
    a("\tmovel a1@,d7")
    a("\tmovel sp@(%d),a5" % (arg + 20))
    a("\tmovel sp@(%d),a1" % (arg + 24))
    a("\tmovel a1@,d0")
    a("\taddl d0,d0")
    a("\taddl d0,d0")
    a("\tsubal d0,a5")                                   # below the *nunder there
    a("\tmovel sp@(%d),a1" % (arg + 28))
    a("\tsubql #1,d3")
    a("\tjmi Lpq_out")
    a("Lpq_loop:")
    a("\tmovel a6@+,d2")
    a("\tmovel d2,d0")
    a("\tandl #%d,d0" % (7 << 14))
    a("\tjeq Lpq_np")
    a("\tcmpl #%d,d0" % (5 << 14))
    a("\tjeq Lpq_next")                                  # a queen promotion: not quiet
    a("\tcmpl d4,d2")
    a("\tjeq Lpq_next")
    a("\tmovel d2,a5@")                                  # an under-promotion, aside
    a("\tsubql #4,a5")
    a("\tjra Lpq_next")
    a("Lpq_np:")
    a("\tbtst #17,d2")
    a("\tjne Lpq_next")                                  # a capture
    for r in ("d4", "d5", "d6", "d7"):
        a("\tcmpl %s,d2" % r)
        a("\tjeq Lpq_next")                              # tried already
    a("\tmovel d2,a2@+")
    a("\tmoveq #127,d0")
    a("\tandw d2,d0")
    a("\taddw d0,d0")
    a("\taddw d0,d0")
    a("\tmoveb a3@(3,d0:l),d0")
    a("\tandw #15,d0")                                   # the piece
    a("\tlslw #7,d0")
    a("\tmovew d2,d1")
    a("\tlsrw #7,d1")
    a("\tandw #127,d1")                                  # to
    a("\torw d1,d0")
    a("\taddw d0,d0")
    a("\taddw d0,d0")
    a("\tmovel a1@(0,d0:l),a0@+")
    a("Lpq_next:")
    a("\tdbra d3,Lpq_loop")
    a("Lpq_out:")
    a("\tmovel sp@(%d),d0" % (arg + 20))                 # *nunder from the slot pointer
    a("\tsubl a5,d0")
    a("\tasrl #2,d0")
    a("\tmovel sp@(%d),a1" % (arg + 24))
    a("\tmovel d0,a1@")
    a("\tmovel a2,d0")
    a("\tsubl sp@(%d),d0" % (arg + 4))
    a("\tasrl #2,d0")
    a("\tmoveml sp@+,%s" % RESTORE)
    a("\trts")
    return "\n".join(L) + "\n"



def mobscan():
    """void mobility_scan_68k(const Board *b, MobRaw *r, int st): eval.c mobility_raw_c(), the
    mobility scan's raw counts (18 Dec 2026): per side and kind (knight .. queen) the safe squares
    its pieces attack (r->n) and the squares of the enemy king's zone they attack (r->z), and per
    side the pieces that attack the zone at all (r->katt_n). First the marks: each side's own
    squares, and the squares each side's pawns guard, stamped st in the other side's map
    (unsafe_mark, eval.c). Then the rays, one loop per direction with its steps as constants.
    68000 instructions only, so both sets carry the same code. a0 squares, a1 the side's map,
    a2 the piece's square in that map, a3 the piece list, a4 and a6 the ray in the squares and
    the map, a5 the results; d2 near_king's offset from the map (the zone by the same index),
    d3 zone count, d4 safe count, d5 the square x 4, d6 pieces left, d7 the stamp, d1 OFF."""
    L = []
    a = L.append
    SQ, PL, PC, KG = LAYOUT["B_SQ"], LAYOUT["B_PLIST"], LAYOUT["B_PCOUNT"], LAYOUT["B_KING"]
    MAP = 48 + 128 + 48                     # unsafe_mark's rows (SQ_MARGIN + 128 + SQ_MARGIN)
    a("| mobility_scan_68k(b, r, st): eval.c mobility_raw_c(), the same counts for every board.")
    a("| Generated by m68k/gen/gen_asm68k.py; do not edit.")
    a("\t.text")
    a("\t.align 1")
    a("\t.globl _mobility_scan_68k")
    a("_mobility_scan_68k:")
    a("\tmoveml %s,sp@-" % SAVE)
    arg = lambda k: 4 + 4 * NSAVE + 4 * k
    a("\tmovel sp@(%d),a5" % arg(1))
    a("\tmoveq #0,d0")
    for k in range(0, 72, 4):
        a("\tmovel d0,a5@(%d)" % k)
    a("\tmoveb sp@(%d),d7" % (arg(2) + 3))
    a("\tmovel sp@(%d),a0" % arg(0))
    a("\tlea a0@(%d),a0" % SQ)                  # the squares; the board is read through sp
    a("\tmoveq #%d,d1" % 0x17)                  # OFF
    # the marks
    for c in (0, 1):
        pa, pb, pawn = (15, 17, 1) if c == 0 else (-15, -17, 9)
        a("\tmovel sp@(%d),a3" % arg(0))
        a("\tmovel a3@(%d),d6" % (PC + 4 * c))
        a("\tlea a3@(%d),a3" % (PL + 64 * c))
        a("\tlea _unsafe_mark,a1")
        a("\tlea a1@(%d),a1" % (MAP * c + 48))
        a("\tlea _unsafe_mark,a2")
        a("\tlea a2@(%d),a2" % (MAP * (1 - c) + 48))
        a("Lms_m%d:" % c)
        a("\tmovel a3@+,d5")
        a("\tmoveb d7,a1@(0,d5:l)")
        a("\tmovel d5,d0")
        a("\taddl d0,d0")
        a("\taddl d0,d0")
        a("\tcmpw #%d,a0@(2,d0:l)" % pawn)
        a("\tjne Lms_m%d_n" % c)
        a("\tmoveb d7,a2@(%d,d5:l)" % pa)
        a("\tmoveb d7,a2@(%d,d5:l)" % pb)
        a("Lms_m%d_n:" % c)
        a("\tsubql #1,d6")
        a("\tjne Lms_m%d" % c)
    # the rays
    rook, bishop = [1, -1, 16, -16], [15, -15, 17, -17]
    knight = [33, 31, 18, 14, -14, -18, -31, -33]
    for c in (0, 1):
        o = 1 - c
        a("\tmovel sp@(%d),a3" % arg(0))
        a("\tmovel a3@(%d),d6" % (PC + 4 * c))
        a("\tlea _unsafe_mark,a1")
        a("\tlea a1@(%d),a1" % (MAP * c + 48))
        a("\tlea _near_king,a2")
        a("\tlea a2@(119),a2")
        a("\tsubal a3@(%d),a2" % (KG + 4 * o))       # near_king + 119 - the enemy king's square
        a("\tmovel a2,d2")
        a("\tsubl a1,d2")                           # its offset from this side's map
        a("\tlea a3@(%d),a3" % (PL + 64 * c))
        a("Lms_p%d:" % c)
        a("\tmovel a3@+,d5")
        a("\tmovel a1,a2")
        a("\taddal d5,a2")                          # the piece's square in the map
        a("\taddl d5,d5")
        a("\taddl d5,d5")
        a("\tmovew a0@(2,d5:l),d0")
        a("\tandw #7,d0")
        a("\tmoveq #0,d3")
        a("\tmoveq #0,d4")
        for k, name in ((2, "n"), (3, "b"), (4, "r"), (5, "q")):
            a("\tcmpw #%d,d0" % k)
            a("\tjeq Lms_%s%d" % (name, c))
        a("\tjra Lms_next%d" % c)                   # a pawn or the king
        # the knight: eight single steps
        a("Lms_n%d:" % c)
        a("\tlea a0@(0,d5:l),a4")
        for j, d in enumerate(knight):
            a("\tcmpw a4@(%d),d1" % (4 * d + 2))
            a("\tjeq Lms_n%d_%d" % (c, j))
            a("\ttstb a2@(%d,d2:l)" % d)
            a("\tjeq Lms_n%d_%dz" % (c, j))
            a("\taddql #1,d3")
            a("Lms_n%d_%dz:" % (c, j))
            a("\tcmpb a2@(%d),d7" % d)
            a("\tjeq Lms_n%d_%d" % (c, j))
            a("\taddql #1,d4")
            a("Lms_n%d_%d:" % (c, j))
        a("\tmoveq #0,d0")
        a("\tjra Lms_add%d" % c)
        # the sliders: one loop per direction
        for name, kind, dirs in (("b", 3, bishop), ("r", 4, rook), ("q", 5, rook + bishop)):
            a("Lms_%s%d:" % (name, c))
            for j, d in enumerate(dirs):
                lab = "Lms_%s%d_%d" % (name, c, j)
                a("\tlea a0@(0,d5:l),a4")
                a("\tmovel a2,a6")
                a("%s:" % lab)
                a("\tlea a4@(%d),a4" % (4 * d))
                a("\tlea a6@(%d),a6" % d)
                a("\tmovew a4@(2),d0")
                a("\tcmpw d1,d0")
                a("\tjeq %s_e" % lab)
                a("\ttstb a6@(0,d2:l)")
                a("\tjeq %s_z" % lab)
                a("\taddql #1,d3")
                a("%s_z:" % lab)
                a("\tcmpb a6@,d7")
                a("\tjeq %s_u" % lab)
                a("\taddql #1,d4")
                a("%s_u:" % lab)
                a("\ttstw d0")
                a("\tjeq %s" % lab)
                a("%s_e:" % lab)
            a("\tmoveq #%d,d0" % (4 * (kind - 2)))
            a("\tjra Lms_add%d" % c)
        # the piece's counts to its kind's slots: n at 16c + 4j, z at 32 + 16c + 4j, katt_n at 64 + 4c
        a("Lms_add%d:" % c)
        a("\taddl d4,a5@(%d,d0:l)" % (16 * c))
        a("\ttstl d3")
        a("\tjeq Lms_next%d" % c)
        a("\taddl d3,a5@(%d,d0:l)" % (32 + 16 * c))
        a("\taddql #1,a5@(%d)" % (64 + 4 * c))
        a("Lms_next%d:" % c)
        a("\tsubql #1,d6")
        a("\tjne Lms_p%d" % c)
    a("\tmoveml sp@+,%s" % RESTORE)
    a("\trts")
    return "\n".join(L) + "\n"

def diag_test(a, reg, label):
    """Jump to label if the step in reg is a diagonal one (+-15, +-17)."""
    for d in (15, 17, -15, -17):
        a(("\tcmpw #" if T68000 else "\tcmpl #") + "%d,%s" % (d, reg))
        a("\tjeq %s" % label)


CALLEE_SAVED = ["d2", "d3", "d4", "d5", "d6", "d7", "a2", "a3", "a4", "a5", "a6"]
# MOVEM's mask to and from memory other than by predecrement: bit k is d0..d7, a0..a7.
CALLEE_SAVED_ALL = ["d%d" % k for k in range(8)] + ["a%d" % k for k in range(8)]


def regs_used(text):
    """The callee-saved registers a routine's code names, its register saves aside."""
    used = set()
    for line in text.splitlines():
        code = line.split("|")[0]
        if "moveml" in code:
            if "sp@" not in code:               # a block copy: its registers are the routine's
                mask = re.search(r"#(0x[0-9a-f]+)", code).group(1)
                used.update(r for k, r in enumerate(CALLEE_SAVED_ALL) if int(mask, 16) >> k & 1)
            continue
        used.update(re.findall(r"\b([ad][2-7])\b", code))
    return used - {"a7"}


def minimal_save(gen, spare=None):
    """gen() written again with SAVE, RESTORE and NSAVE set to the registers it uses (and the
    68000 translation's spare register, which must be saved though unused): a routine that
    needs seven registers saves seven, not eleven (17 Dec 2026). On the 68000 a MOVEM of n long
    words costs 8 + 8n clocks going out and 12 + 8n coming back, and the routines run some
    300,000 times a bench. The routine is generated twice: once to learn its registers, once
    with the argument offsets that follow from them."""
    global SAVE, RESTORE, NSAVE
    full = (SAVE, RESTORE, NSAVE)
    used = regs_used(gen()) | ({spare} if spare else set())
    regs = [r for r in CALLEE_SAVED if r in used]
    pre = sum(1 << (15 - int(r[1])) if r[0] == "d" else 1 << (7 - int(r[1])) for r in regs)
    post = sum(1 << int(r[1]) if r[0] == "d" else 1 << (8 + int(r[1])) for r in regs)
    SAVE, RESTORE, NSAVE = "#0x%x" % pre, "#0x%x" % post, len(regs)
    try:
        text = gen()
    finally:
        SAVE, RESTORE, NSAVE = full
    assert regs_used(text) | ({spare} if spare else set()) == used, gen.__name__
    return text


def check(text):
    """The C preprocessor that NeXT cc runs over .s files chokes on a lone apostrophe."""
    for n, line in enumerate(text.splitlines(), 1):
        if "'" in line or '"' in line:
            raise SystemExit("gen_asm68k: quote in generated line %d: %s" % (n, line))
    return text


def main_68000(m68k):
    """The 68000 set: M68K/68000/*.s for the D-NIX assembler (to68000.py)."""
    global T68000
    import sys
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    import to68000
    T68000 = True
    out = os.path.join(m68k, "68000")
    os.makedirs(out, exist_ok=True)
    # (file, routine text, spare address register: saved and unused, for the operands the
    # 68000 cannot address directly)
    # (The translator's rebasing of the board register, see to68000.translate(), served the
    # translated make/unmake until 17 Dec 2026; the 68000's own routines base it themselves.)
    rebase = {}
    for name, text, spare in (("seeatt", seeatt000(), None),
                              ("genfull", minimal_save(genfull000), None),
                              ("evaluate", evaluate000(), None),
                              ("pawnfill", minimal_save(pawnfill), None),
                              ("qsearch", reg_variant(qsearch68k)[0], None),
                              ("sortstable", minimal_save(sortstable68k).replace("_sort_stable_68k", "_sort_merge_68k"),
                               None),
                              ("pickcap", minimal_save(pickcap68k), None),
                              ("mobscan", minimal_save(mobscan), None)):
        with open(os.path.join(out, name + ".s"), "w") as f:
            f.write(to68000.translate(text, name, spare, rebase.get(name)))
    import net000                                       # written in the assembler's own syntax
    with open(os.path.join(out, "net.s"), "w") as f:
        weights = open(os.path.join(os.path.dirname(M68K), "c", "net_weights.h")).read()
        width = weights.split("#define NET_H ")[1].split()[0]
        f.write(net000.text(LAYOUT, int(width), shift=net000.shift(weights), look=net000.split(weights)))
    T68000 = False
    # The routines written for the 68000 itself, not translated (24 Dec 2026)
    import native000
    for name, gen in native000.ROUTINES.items():
        with open(os.path.join(out, name + ".s"), "w") as f:
            f.write(check(gen()))
    late = os.path.join(m68k, "68000-late")             # in the place of the set's own, with WILLI_LATE_SUMS
    os.makedirs(late, exist_ok=True)
    with open(os.path.join(late, "makemove.s"), "w") as f:
        f.write(check(native000.makemove(late=True)))
    import search000                                    # only with WILLI_LATE_SUMS: the search of a program with fixed options
    with open(os.path.join(late, "net.s"), "w") as f:
        f.write(net000.text(LAYOUT, int(width), late=True, quiet=net000.quiet(weights), shift=net000.shift(weights),
                            look=net000.split(weights)))
    search000.TT12 = native000.TT12 = int(width) == 96          # entries of 12 bytes (c/tt.h), so that 192 KB of table fit beside the network's second table
    with open(os.path.join(late, "search.s"), "w") as f:
        f.write(check(search000.searchnode()))
    with open(os.path.join(late, "qsearchtt.s"), "w") as f:
        f.write(check(native000.qsearchtt(late=True)))
    with open(os.path.join(late, "genquiet.s"), "w") as f:
        f.write(check(search000.genquiets()))
    with open(os.path.join(late, "evasions.s"), "w") as f:
        f.write(check(search000.genevasions()))
    for name, gen in native000.APPEND.items():
        with open(os.path.join(out, name + ".s"), "a") as f:
            f.write(check(gen()))


def main_68020(m68k):
    """The 68020-040 set: M68K/68020-040/*.s; the 68020-030 set, M68K/68020-030/*.s, the same
    routines in the forms the 68020 and 68030 run faster (to68030.py, 17 Dec 2026); and
    M68K/layout.h."""
    import sys
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    import to68030
    out = os.path.join(m68k, "68020-040")
    out030 = os.path.join(m68k, "68020-030")
    os.makedirs(out, exist_ok=True)
    os.makedirs(out030, exist_ok=True)
    for name, parts in (("gencap", (gencap020,)), ("seeatt", (seeatt,)),
                        ("givescheck", (giveschk,)), ("seege", (seege68k,)),
                        ("attacked", (attacked68k,)), ("evaluate", (evaluate68k,)),
                        ("genfull", (genfull,)), ("makemove", (makemove, unmakemove)),
                        ("pawnfill", (pawnfill,)), ("qsearch", (qsearch68k,)),
                        ("qsearchtt", (qsearchtt68k,)),
                        ("checkinfo", (checkinfo68k,)), ("legalfilt", (legalfilt68k,)),
                        ("sortstable", (sortstable68k,)), ("pickcap", (pickcap68k,)),
                        ("pickquiet", (pickquiet68k,)), ("mobscan", (mobscan,))):
        text = "".join(check(minimal_save(g)) for g in parts)
        with open(os.path.join(out, name + ".s"), "w") as f:
            f.write(text)
        with open(os.path.join(out030, name + ".s"), "w") as f:
            f.write(check(to68030.transform(text, name)))
    text = "".join(check(minimal_save(lambda: g(late=True))) for g in (makemove, unmakemove))
    for where, t in ((out, text), (out030, to68030.transform(text, "makemove"))):   # with WILLI_LATE_SUMS
        os.makedirs(where + "-late", exist_ok=True)
        with open(os.path.join(where + "-late", "makemove.s"), "w") as f:
            f.write(check(t))
    import native000
    for name, text in (("enprise", native000.enprise(own_entry=False)), ("pseudoleg", native000.pseudoleg())):
        text = check(native000.mit(text))                                   # instructions all of them have
        with open(os.path.join(out, name + ".s"), "w") as f:
            f.write(text)
        with open(os.path.join(out030, name + ".s"), "w") as f:
            f.write(check(to68030.transform(text, name)))
    text = check(legalnic68k())                                 # a register entry: no saves to fit
    with open(os.path.join(out, "legalnic.s"), "w") as f:
        f.write(text)
    with open(os.path.join(out030, "legalnic.s"), "w") as f:
        f.write(check(to68030.transform(text, "legalnic")))
    import net000
    import net020                                       # the network: two long words a round, or four with the 68040's cache
    weights = open(os.path.join(os.path.dirname(M68K), "c", "net_weights.h")).read()
    width = int(weights.split("#define NET_H ")[1].split()[0])
    for where, unroll in ((out030, 2), (out, 4)):
        with open(os.path.join(where, "net.s"), "w") as f:
            f.write(net020.text(width, unroll, net000.shift(weights)) if width <= 64 else "| none for %d sums: c/net.c does it all\n" % width)
    with open(os.path.join(m68k, "layout.h"), "w") as f:
        f.write("/* Board offsets the 68k routines assume (m68k/gen/gen_asm68k.py; do not edit). */\n")
        for k, v in LAYOUT.items():
            f.write("#define ASM_%s %d\n" % (k, v))
        f.write("#define ASM_NET_PARTS %d\n" % (1 << net000.shift(weights)))      # c/net.c refuses routines of another unit than its own
        if width > 64:
            f.write("#define ASM_NET_MORE %d\n" % (width - 64))                   # and of another width
            f.write("#define ASM_TT12 1\n")                                       # m68k/68000-late knows the table with entries of 12 bytes
        for k, v in W_OFF.items():
            f.write("#define ASM_W_%s %d\n" % (k.upper(), v))
        for k, v in PE.items():
            f.write("#define ASM_PE_%s %d\n" % (k.upper(), v))
        for k, v in QS.items():
            f.write("#define ASM_QS_%s %d\n" % (k.upper(), v))
        for k, v in TT.items():
            f.write("#define ASM_TT_%s %d\n" % (k.upper(), v))
        f.write("#define ASM_TT_MATE_BOUND %d\n" % MATE_BOUND)
        for k, v in CI.items():
            f.write("#define ASM_CI_%s %d\n" % (k.upper(), v))
        import search000
        for k, v in search000.TUNED.items():
            f.write("#define ASM_T_%s %d\n" % (k, v))


if __name__ == "__main__":
    import sys
    args = sys.argv[1:]
    if args and (len(args) != 2 or args[0] != "--out"):
        raise SystemExit("usage: gen_asm68k.py [--out DIR]")
    target = args[1] if args else M68K
    main_68020(target)
    main_68000(target)
