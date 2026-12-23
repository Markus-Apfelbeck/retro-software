"""The network's evaluation (c/net.c) for the 68000, written by gen_asm68k.py to m68k/68000/net.s.

Four sums of 8 bits share a long word. What costs time here, and what was done about it (MC68000 User's Manual, rev. 8,
tables 8-1 to 8-11):
  - a view's step is one MOVEM each way and an ADD.L (An)+,Dn and a SUB.L (An)+,Dn a long word: 204 clocks for 16 sums;
  - the rows of both views are found first, by two tables of one index each, so that the piece and its squares need no
    second look; the second view's rows wait on the stack;
  - the output has no test and no multiplication: one table a sum holds clip and product for all 256 values of its byte.
Castling, a count from nothing and a piece's kind several moves ago are the C's (net_castle(), net_recount(),
net_piece_then()).

Our own code, MIT licence.
"""


def text(L, sums=16, ring=128, far=12):
    o = []
    a = o.append
    words = sums // 4
    regs = ",".join("d%d" % i for i in range(words))
    assert words in (2, 4)
    lo = L["B_KEY"]
    hist, undo = L["B_HIST"], L["UNDO_SIZE"]
    a("| The network's evaluation for the 68000 (c/net.c); written by m68k/gen/net000.py; do not edit.")
    a("| Register entry _net_eval_68k_r (docs/ABI.md): a4 the board, the score back in d0; it changes d0-d3 and a0-a2.")
    a("\t.text")
    a("\t.align 1")
    a("\t.globl _net_eval_68k_r")
    a("_net_eval_68k_r:")
    # kings and pawns only, or a king alone: the hand-set evaluation
    a("\ttstw %d(a4)" % (L["B_PHASE"] + 2))
    a("\tjeq _evaluate_hand_68k_r")
    a("\tmoveq #1,d0")
    a("\tcmpb %d(a4),d0" % (L["B_PCOUNT"] + 3))
    a("\tjeq _evaluate_hand_68k_r")
    a("\tcmpb %d(a4),d0" % (L["B_PCOUNT"] + 7))
    a("\tjeq _evaluate_hand_68k_r")
    a("\tmoveml #<d4,d5,d6,d7,a3,a5,a6>,-(a7)")
    a("\tlea _net_key,a3")
    a("| the place of the board's own ply: does it hold already?")
    a("\tmoveq #0,d6")
    a("\tmovw %d(a4),d6" % (L["B_PLY"] + 2))
    a("\tmovl d6,d0")
    a("\tandw #%d,d0" % (ring - 1))
    a("\tlslw #3,d0")
    a("\tlea 0(a3,d0),a0")
    a("\tmovl %d(a4),d1" % lo)
    a("\tmovl %d(a4),d2" % (lo + 4))
    a("\tcmpl (a0),d1")
    a("\tjne Lnt_new")
    a("\tcmpl 4(a0),d2")
    a("\tjeq Lnt_out")
    a("Lnt_new:")
    a("\tmovl d1,(a0)+")
    a("\tmovl d2,(a0)")
    a("| back along the undo records (a5) to a ply whose place holds: d6 that ply, d7 the steps from there")
    a("\tmovw d6,d0")
    a("\tmulu #%d,d0" % undo)
    a("\tlea %d(a4),a5" % (hist - undo))
    a("\taddl d0,a5")
    a("\tmoveq #0,d7")
    a("Lnt_back:")
    a("\tsubqw #1,d6")
    a("\tjmi Lnt_count")
    a("\taddqw #1,d7")
    a("\tmovl d6,d0")
    a("\tandw #%d,d0" % (ring - 1))
    a("\tlslw #3,d0")
    a("\tlea 0(a3,d0),a0")
    a("\tmovl 24(a5),d1")
    a("\tcmpl (a0)+,d1")
    a("\tjne Lnt_older")
    a("\tmovl 28(a5),d1")
    a("\tcmpl (a0),d1")
    a("\tjeq Lnt_step")
    a("Lnt_older:")
    a("\tcmpw #%d,d7" % far)
    a("\tjeq Lnt_count")
    a("\tlea -%d(a5),a5" % undo)
    a("\tjra Lnt_back")
    a("Lnt_count:")
    a("\tmovl a4,-(a7)")
    a("\tjbsr _net_recount")
    a("\taddql #4,a7")
    a("\tjra Lnt_out")
    a("| one move forward: from the sums a6 to the sums a3 of the next place")
    a("Lnt_step:")
    a("\tmovl (a5),d3")                                 # the move
    a("\tjeq Lnt_pass")
    a("\tmovl d3,d5")
    a("\tlsrl #7,d5")
    a("\tmoveq #127,d4")
    a("\tandl d4,d5")                                   # its target square
    a("\tandl d3,d4")                                   # and where it came from
    a("\tmoveq #1,d0")
    a("\tcmpw d0,d7")
    a("\tjne Lnt_then")
    a("\tmovl d5,d0")
    a("\taddw d0,d0")
    a("\taddw d0,d0")
    a("\tlea %d(a4),a0" % (L["B_SQ"] + 3))
    a("\tmoveq #0,d2")
    a("\tmoveb 0(a0,d0),d2")                            # the piece on the target square
    a("Lnt_piece:")
    a("\tmovl d2,d1")                                   # what left the other one: the same, or a pawn
    a("\tmovl d3,d0")
    a("\tandl #%d,d0" % (7 << 14))
    a("\tjeq Lnt_rows")
    a("\tandw #8,d1")
    a("\taddqw #1,d1")
    a("Lnt_rows:")
    for r in ("d1", "d2", "d4", "d5"):
        a("\taddw %s,%s" % (r, r))
        a("\taddw %s,%s" % (r, r))
    a("\tlea _net_rows,a2")
    a("\tlea _net_square,a3")

    def rows(cap):
        """The rows of view 1 to the stack, of view 0 to a0 (on), a1 (off) and a6 (taken)."""
        for v in (1, 0):
            for i, (p, s, r) in enumerate((("d2", "d5", "a0"), ("d1", "d4", "a1"), ("d3", "d0", "a6"))[:2 + cap]):
                a("\tmovl %d(a2,%s),%s" % (64 * v, p, r))
                a("\taddw %d(a3,%s),%s" % (2 * v, s, r))
            if v:
                a("\tmoveml #<a0,a1%s>,-(a7)" % (",a6" if cap else ""))

    shift = 3 + words // 2                              # the bytes of a place: 16 or 32

    def places():
        """a6 the sums of ply d6, a3 those of the next, which is d6 from here on."""
        a("\tmovl d6,d0")
        a("\taddqw #1,d6")
        a("\tmovl d6,d1")
        for r in ("d0", "d1"):
            a("\tandw #%d,%s" % (ring - 1, r))
            a("\tlslw #%d,%s" % (shift, r))
        a("\tlea _net_sum,a3")
        a("\tlea 0(a3,d0),a6")
        a("\tlea 0(a3,d1),a3")

    def view(cap):
        a("\tmoveml (a6)+,#<%s>" % regs)
        for op, r in (("addl", "a0"), ("subl", "a1"), ("subl", "a2"))[:2 + cap]:
            for i in range(words):
                a("\t%s (%s)+,d%d" % (op, r, i))
        a("\tmoveml #<%s>,(a3)" % regs)

    a("\tmovl 4(a5),d0")                                # the piece taken, 0 for none
    a("\tjne Lnt_take")
    for cap in (0, 1):
        if cap:
            a("Lnt_take:")
            a("| the taken piece d3 and its square d0: the target, or behind it en passant")
            a("\tmovl d0,d3")
            a("\taddw d3,d3")
            a("\taddw d3,d3")
            a("\tmovl d5,d0")                           # squares are scaled by 4 here
            a("\tbtst #%d,1(a5)" % (18 - 16))
            a("\tjeq Lnt_tsq")
            a("\tandw #%d,d0" % (7 * 4))
            a("\tmovw d4,-(a7)")
            a("\tandw #%d,(a7)" % (0x70 * 4))
            a("\taddw (a7)+,d0")
            a("Lnt_tsq:")
        rows(cap)
        if cap:
            a("\tmovl a6,a2")
        places()
        view(cap)
        a("\tlea %d(a3),a3" % (4 * words))
        a("\tmoveml (a7)+,#<a0,a1%s>" % (",a2" if cap else ""))
        view(cap)
        if not cap:
            a("\tbtst #%d,1(a5)" % (19 - 16))
            a("\tjne Lnt_castle")
        a("Lnt_next%d:" % cap)
        a("\tsubqw #1,d7")
        a("\tjeq Lnt_out")
        a("\tjra Lnt_keep")
    a("| the place on the way holds now as well: the next record keeps its key")
    a("Lnt_keep:")
    a("\tlea %d(a5),a5" % undo)
    a("\tlea _net_key,a3")
    a("\tmovl d6,d0")
    a("\tandw #%d,d0" % (ring - 1))
    a("\tlslw #3,d0")
    a("\tlea 0(a3,d0),a0")
    a("\tmovl 24(a5),(a0)+")
    a("\tmovl 28(a5),(a0)")
    a("\tjra Lnt_step")
    a("Lnt_pass:")
    places()
    for i in range(2 * words):
        a("\tmovl (a6)+,(a3)+")
    a("\tjra Lnt_next0")
    a("Lnt_then:")
    a("\tmovl d5,-(a7)")
    a("\tmovl d7,d0")
    a("\tsubql #1,d0")
    a("\tmovl d0,-(a7)")
    a("\tmovl a5,-(a7)")
    a("\tmovl a4,-(a7)")
    a("\tjbsr _net_piece_then")
    a("\tlea 16(a7),a7")
    a("\tmovl d0,d2")
    a("\tjra Lnt_piece")
    a("Lnt_castle:")
    a("\tmovl (a5),-(a7)")
    a("\tmovl d6,-(a7)")
    a("\tjbsr _net_castle")
    a("\taddql #8,a7")
    a("\tjra Lnt_next0")
    a("| the output: the side to move's view first")
    a("Lnt_out:")
    a("\tmoveq #0,d0")
    a("\tmovw %d(a4),d0" % (L["B_PLY"] + 2))
    a("\tandw #%d,d0" % (ring - 1))
    a("\tlslw #%d,d0" % shift)
    a("\tlea _net_sum,a0")
    a("\taddl d0,a0")
    a("\tlea _net_product,a1")
    a("\tmovw _net_out_bias,d1")
    a("\ttstb %d(a4)" % (L["B_SIDE"] + 3))
    a("\tjne Lnt_black")

    def half():
        for i in range(sums):
            a("\tmoveq #0,d0")
            a("\tmoveb (a0)+,d0")
            a("\taddw d0,d0")
            a("\taddw 0(a1,d0),d1")
            a("\tlea 512(a1),a1")

    half()
    half()
    a("Lnt_done:")
    a("\tasrw #3,d1")
    a("\tmovw d1,d0")
    a("\textl d0")
    a("\tmoveml (a7)+,#<d4,d5,d6,d7,a3,a5,a6>")
    a("\trts")
    a("Lnt_black:")
    a("\tlea %d(a0),a0" % (4 * words))
    half()
    a("\tlea -%d(a0),a0" % (8 * words))
    half()
    a("\tjra Lnt_done")
    return "\n".join(o) + "\n"
