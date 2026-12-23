#!/usr/bin/env python3
"""Routines of the 68000 set written for the 68000 itself (24 Dec 2026), in the D-NIX assembler's syntax.

gen_asm68k.py writes them to m68k/68000/ in the place of the forms that to68000.py made of the
68020-040 routines. Each equals the same C function as the form it replaces, and runs beside it on
every call in the check build. What they share:
  * the squares are ints, so a cell's piece code is its low word: tstw/movw of that word are 4
    clocks cheaper than the long word, and a pointer to it needs no displacement;
  * a ray is walked by displacements from its first cell (movw d(a1),d0; jne: 20 clocks an empty
    square) and not by moving a pointer (30): the piece at its end is what is asked first, its
    square only when the piece counts.

Our own code, MIT licence.
"""
VALUE = [0, 100, 320, 330, 500, 900, 20000, 0]      # see.c piece_value[]
B_SIDE, B_KING, B_COUNT = 896, 904, 1608
DIAG = [15, -15, 17, -17]                           # king_steps[4..7]
LINE = [1, -1, 16, -16]                             # king_steps[0..3]
KNIGHT = [33, 31, 18, 14, -14, -18, -31, -33]
HEAD = "| Written for the 68000 by m68k/gen/native000.py (gen_asm68k.py); do not edit."


def sub_imm(a, n, reg):
    a("\t%s #%d,%s" % ("subqw" if n <= 8 else "subw", n, reg))


def seege():
    """see_ge_scan_68k: the exchange on one square, decided as soon as its outcome is certain."""
    L = []
    a = L.append
    a(HEAD)
    a("| see_ge_scan_68k(b, m, t): see.c see_ge_scan_c(), the same answer for every board, move and bound.")
    a("| Two things are done otherwise than in the C, with the same answer:")
    a("|   - the bound that ends the scan is asked before the next attacker is looked for, not after: no")
    a("|     recapture gains more than the piece it takes, so a bound above that piece settles the")
    a("|     exchange whether there is a recapture or not (the C finds the attacker first);")
    a("|   - the rays are not remembered: most exchanges end after one or two looks.")
    a("| Register entry _see_ge_68k_r: a4 the board, a3 its squares, d0 the move, d1 the bound t; the answer")
    a("| in d0; d0-d3, a0-a2 changed. _see_go_68k_r: the same for a plain capture with d2 = victim - t >= 0,")
    a("| d3 = the value of the capturing piece > d2, a1 and a2 the low words of the cells of to and from.")
    a("| Two loops, one for each side to move; a turn of a loop is two looks. In the first (the side")
    a("| recaptured from) the exchange holds if the gain of the recapture is at most d2, d3 being the piece on")
    a("| the square; in the second it holds if the gain is at least d3, d2 being the piece. The lifted")
    a("| pieces are on the stack (cell, then piece), a 0 under them.")
    a("\t.text")
    a("\t.align 1")
    a("\t.globl _see_ge_scan_68k")
    a("\t.globl _see_ge_68k_r")
    a("\t.globl _see_go_68k_r")
    a("_see_ge_scan_68k:")
    a("\tmoveml #<a2,a3,a4,d2,d3>,-(a7)")
    a("\tmovl 24(a7),a4")
    a("\tmovl 28(a7),d0")
    a("\tmovl 32(a7),d1")
    a("\tlea 192(a4),a3")
    a("\tjbsr _see_ge_68k_r")
    a("\tmoveml (a7)+,#<a2,a3,a4,d2,d3>")
    a("\trts")
    a("_see_ge_68k_r:")
    a("\tmoveq #0,d2")
    a("\tmovw d0,d2")
    a("\tandw #0x3f80,d2")
    a("\tlsrw #5,d2")
    a("\tlea 2(a3,d2),a1")
    a("\tmoveq #127,d3")
    a("\tandw d0,d3")
    a("\taddw d3,d3")
    a("\taddw d3,d3")
    a("\tlea 2(a3,d3),a2")
    a("\tlea Lsg_val,a0")
    a("\tmovl d0,d2")
    a("\tandl #%d,d2" % ((7 << 14) | (2 << 17)))
    a("\tjne Lsg_special")
    a("\tmoveq #0,d3")
    a("\tmovb 1(a1),d3")
    a("\taddw d3,d3")
    a("\tmovw 0(a0,d3),d2")
    a("\tmoveq #0,d3")
    a("\tmovb 1(a2),d3")
    a("\taddw d3,d3")
    a("\tmovw 0(a0,d3),d3")
    a("\tsubw d1,d2")
    a("\tjlt Lsg_no0")
    a("\tcmpw d2,d3")
    a("\tjle Lsg_yes0")
    a("_see_go_68k_r:")
    a("\tmoveq #0,d1")
    a("\tmovl d1,-(a7)")
    a("\tmovw (a2),-(a7)")
    a("\tmovl a2,-(a7)")
    a("\tmovw d1,(a2)")
    a("Lsg_side:")
    a("\ttstb %d(a4)" % (B_SIDE + 3))
    a("\tjne Lsg_b_u")
    for mover, col in ((0, "w"), (1, "b")):
        for upper in (True, False):
            side = 1 - mover if upper else mover
            T = "Lsg_%s_%s" % (col, "u" if upper else "l")
            other = "Lsg_%s_%s" % (col, "l" if upper else "u")
            own = 8 * side
            bound, piece = ("d2", "d3") if upper else ("d3", "d2")
            none, good = ("Lsg_yes", "Lsg_no") if upper else ("Lsg_no", "Lsg_yes")
            cnt = lambda k: B_COUNT + 4 * (own + k) + 3
            a(T + ":")
            a("\tmoveq #%d,d0" % (own + 1))
            pawns = [-15, -17] if side == 0 else [15, 17]
            for i, o in enumerate(pawns):
                a("\tcmpb %d(a1),d0" % (4 * o + 1))
                a("\tjeq %s_p%d" % (T, i))
            a("\ttstb %d(a4)" % cnt(2))
            a("\tjeq %s_nn" % T)
            a("\taddqw #1,d0")
            for i, o in enumerate(KNIGHT):
                a("\tcmpb %d(a1),d0" % (4 * o + 1))
                a("\tjeq %s_n%d" % (T, i))
            a(T + "_nn:")
            a("\tsubl a0,a0")
            for grp, dirs, kind, keep in (("d", DIAG, 3, "a0"), ("o", LINE, 4, "a2")):
                a("\tmovb %d(a4),d0" % cnt(kind))
                a("\torb %d(a4),d0" % cnt(5))
                a("\tjeq %s_%sx" % (T, grp))
                if grp == "o":
                    a("\tsubl a2,a2")
                for i, d in enumerate(dirs):
                    G = "%s_%s%d" % (T, grp, i)
                    for k in range(1, 8):
                        a("\tmovw %d(a1),d0" % (4 * d * k))
                        a("\tjne %s" % G)
                    a("\tjra %sn" % G)
                    a(G + "q:")                     # the first queen of the group is remembered
                    a("\tmovl %s,d0" % keep)
                    a("\tjne %sn" % G)
                    a("\tmovw #%d,%s" % (4 * d, keep))
                    a("\tjra %sn" % G)
                    a(G + ":")
                    sub_imm(a, own + kind, "d0")
                    a("\tjeq %sf" % G)
                    a("\tsubqw #%d,d0" % (5 - kind))
                    a("\tjeq %sq" % G)
                    a(G + "n:")
                if grp == "o":
                    a("\tmovl a2,d1")
                    a("\tjne %s_q" % T)
                    a("\tmovl a0,d1")
                    a("\tjne %s_q" % T)
                a("%s_%sx:" % (T, grp))
            # no slider: the king, if it stands next to the square (and is not the piece lifted)
            a("\tmovl %d(a4),d0" % (B_KING + 4 * side))
            a("\taddw d0,d0")
            a("\taddw d0,d0")
            a("\tlea 2(a3,d0),a2")
            a("\tmovl a2,d0")
            a("\tsubl a1,d0")
            a("\tjpl %s_kp" % T)
            a("\tnegl d0")
            a(T + "_kp:")
            a("\tsubqw #4,d0")
            a("\tjeq %s_k" % T)
            a("\tsubw #56,d0")
            a("\tjeq %s_k" % T)
            a("\tsubqw #4,d0")
            a("\tjeq %s_k" % T)
            a("\tsubqw #4,d0")
            a("\tjne %s" % none)
            a(T + "_k:")
            a("\ttstw (a2)")
            a("\tjeq %s" % none)
            # it may capture only if nothing attacks the square once it has left its own
            a("\tclrw (a2)")
            a("\tmoveq #%d,d0" % (1 - side))
            a("\tmovl d0,-(a7)")
            a("\tmovl a1,d0")
            a("\tsubl a3,d0")
            a("\tlsrl #2,d0")
            a("\tmovl d0,-(a7)")
            a("\tmovl a4,-(a7)")
            a("\tjbsr _attacked_68k")
            a("\tlea 12(a7),a7")
            a("\tmovw #%d,(a2)" % (own + 6))
            a("\ttstl d0")
            a("\tjne %s" % none)
            a("\tjra %s" % good)
            # the attacker found: what the recapture leaves, then the bound against its own value
            for i, d in enumerate(DIAG):
                a("%s_d%df:" % (T, i))
                a("\tmoveq #%d,d1" % (4 * d))
                if i < 3:
                    a("\tjra %s_b" % T)
            a(T + "_b:")
            jbound = "jlt" if upper else "jle"      # the end: v < bound (first look), v <= bound (second)

            def settle(v):
                a("\tsubw %s,%s" % (bound, piece))
                a("\tmovw #%d,%s" % (v, bound))
                a("\tcmpw %s,%s" % (piece, bound))
                a("\t%s %s" % (jbound, good))

            settle(VALUE[3])
            a("\tjra %s_walk" % T)
            for i, d in enumerate(LINE):
                a("%s_o%df:" % (T, i))
                a("\tmoveq #%d,d1" % (4 * d))
                if i < 3:
                    a("\tjra %s_r" % T)
            a(T + "_r:")
            settle(VALUE[4])
            a("\tjra %s_walk" % T)
            a(T + "_q:")
            settle(VALUE[5])
            a(T + "_walk:")
            a("\tmovl a1,a2")
            a(T + "_w:")
            a("\taddl d1,a2")
            a("\ttstw (a2)")
            a("\tjeq %s_w" % T)
            a("\tjra %s_lift" % T)
            for i, o in enumerate(KNIGHT):
                a("%s_n%d:" % (T, i))
                a("\tlea %d(a1),a2" % (4 * o))
                if i < 7:
                    a("\tjra %s_n" % T)
            a(T + "_n:")
            settle(VALUE[2])
            a("\tjra %s_lift" % T)
            for i, o in enumerate(pawns):
                a("%s_p%d:" % (T, i))
                a("\tlea %d(a1),a2" % (4 * o))
                if i < 1:
                    a("\tjra %s_p" % T)
            a(T + "_p:")
            settle(VALUE[1])
            a(T + "_lift:")
            a("\tmovw (a2),-(a7)")
            a("\tmovl a2,-(a7)")
            a("\tclrw (a2)")
            if not upper:
                a("\tjra %s" % other)
        # the first look follows the second only by the jump; the second follows the first
    a("Lsg_no:")
    a("\tmoveq #0,d0")
    a("\tjra Lsg_rs")
    a("Lsg_yes:")
    a("\tmoveq #1,d0")
    a("Lsg_rs:")
    a("\tmovl (a7)+,a2")
    a("Lsg_rl:")
    a("\tmovw (a7)+,(a2)")
    a("\tmovl (a7)+,d1")
    a("\tjeq Lsg_out")
    a("\tmovl d1,a2")
    a("\tjra Lsg_rl")
    a("Lsg_no0:")
    a("\tmoveq #0,d0")
    a("Lsg_out:")
    a("\trts")
    a("Lsg_yes0:")
    a("\tmoveq #1,d0")
    a("\trts")
    # promotions and en passant
    a("Lsg_special:")
    a("\tmoveq #0,d3")
    a("\tmovb 1(a1),d3")
    a("\tbtst #18,d0")
    a("\tjeq Lsg_sv")
    a("\tmoveq #1,d3")
    a("Lsg_sv:")
    a("\taddw d3,d3")
    a("\tmovw 0(a0,d3),d2")
    a("\tmoveq #0,d3")
    a("\tmovb 1(a2),d3")
    a("\tmovl d1,-(a7)")
    a("\tmovl d0,d1")
    a("\tlsll #2,d1")
    a("\tswap d1")
    a("\tandw #7,d1")
    a("\tjeq Lsg_sp")
    a("\tmoveq #0,d3")
    a("\tmovw d1,d3")
    a("\taddw d3,d3")
    a("\tmovw 0(a0,d3),d3")
    a("\taddw d3,d2")
    a("\tsubw #%d,d2" % VALUE[1])
    a("\tjra Lsg_sb")
    a("Lsg_sp:")
    a("\taddw d3,d3")
    a("\tmovw 0(a0,d3),d3")
    a("Lsg_sb:")
    a("\tmovl (a7)+,d1")
    a("\tsubw d1,d2")
    a("\tjlt Lsg_no0")
    a("\tcmpw d2,d3")
    a("\tjle Lsg_yes0")
    a("\tbtst #18,d0")
    a("\tjeq _see_go_68k_r")
    a("\tmoveq #0,d1")
    a("\tmovl d1,-(a7)")
    a("\tmovw (a2),-(a7)")
    a("\tmovl a2,-(a7)")
    a("\tmovw d1,(a2)")
    a("\tlea -64(a1),a2")                           # the pawn taken en passant is not on the square
    a("\ttstb %d(a4)" % (B_SIDE + 3))
    a("\tjeq Lsg_ep")
    a("\tlea 64(a1),a2")
    a("Lsg_ep:")
    a("\tmovw (a2),-(a7)")
    a("\tmovl a2,-(a7)")
    a("\tmovw d1,(a2)")
    a("\tjra Lsg_side")
    a("Lsg_val:")
    a("\t.word %s" % ",".join(str(v) for v in VALUE + VALUE))
    return "\n".join(L) + "\n"


ROUTINES = {"seege": seege}
