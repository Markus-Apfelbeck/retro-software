"""The network's evaluation (c/net.c) for the 68000, written by gen_asm68k.py to m68k/68000/net.s.

Four sums of 8 bits share a long word. What costs time here, and what was done about it (MC68000 User's Manual, rev. 8,
tables 8-1 to 8-11):
  - a step works on blocks of four long words: one MOVEM each way, an ADD.L (An)+,Dn and a SUB.L (An)+,Dn a long word;
    both views' rows of a piece and square lie side by side, so that one search and one pointer serve both views;
  - a ply's key and sums share a place, and the way back to the last place that holds ends at its sums;
  - the output has no test and no multiplication: a table holds clip and product for all 256 values of a sum's byte. A
    row of it takes 256 bytes, so that a byte in the upper half of a word is the row's offset, and the sum's place in the
    row is the displacement; one shift serves two sums: 30 clocks a sum.
Castling, a count from nothing and a piece's kind several moves ago are the C's (net_castle(), net_recount(),
net_piece_then()).

Our own code, MIT licence.
"""


def text(L, sums=16, ring=128, far=12):
    o = []
    a = o.append
    blocks = sums // 8                                  # of 16 bytes, both views together
    place = {16: 6, 32: 7, 48: 8, 64: 8}[sums]                        # the shift from a ply to its place
    last = 16 * (blocks - 1)                            # where a3 stands in the sums after a step
    key, undo = L["B_KEY"], L["UNDO_SIZE"]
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
    a("| the place of the board's own ply: does it hold already?")
    a("\tlea _net_ring,a3")
    a("\tmoveq #0,d6")
    a("\tmovw %d(a4),d6" % (L["B_PLY"] + 2))
    a("\tmovl d6,d0")
    a("\tandw #%d,d0" % (ring - 1))
    a("\tlslw #%d,d0" % place)
    a("\tlea 0(a3,d0),a0")
    a("\tmovl %d(a4),d1" % key)
    a("\tmovl %d(a4),d2" % (key + 4))
    a("\tcmpl (a0),d1")
    a("\tjne Lnt_new")
    a("\tcmpl 4(a0),d2")
    a("\tjne Lnt_new")
    a("\taddql #8,a0")
    a("\tjra Lnt_out")
    a("Lnt_new:")
    a("\tmovl d1,(a0)+")
    a("\tmovl d2,(a0)")
    a("| back along the undo records (a5) to a ply whose place holds: d6 that ply, d7 the steps from there")
    a("\tmovw d6,d0")
    a("\tmulu #%d,d0" % undo)
    a("\tlea %d(a4),a5" % (L["B_HIST"] - undo))
    a("\taddl d0,a5")
    a("\tmoveq #0,d7")
    a("Lnt_back:")
    a("\tsubqw #1,d6")
    a("\tjmi Lnt_count")
    a("\taddqw #1,d7")
    a("\tmovl d6,d0")
    a("\tandw #%d,d0" % (ring - 1))
    a("\tlslw #%d,d0" % place)
    a("\tlea 0(a3,d0),a6")
    a("\tmovl 24(a5),d1")
    a("\tcmpl (a6)+,d1")
    a("\tjne Lnt_older")
    a("\tmovl 28(a5),d1")
    a("\tcmpl (a6)+,d1")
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
    a("\tmoveq #0,d0")
    a("\tmovw %d(a4),d0" % (L["B_PLY"] + 2))
    a("\tandw #%d,d0" % (ring - 1))
    a("\tlslw #%d,d0" % place)
    a("\tlea _net_ring+8,a0")
    a("\taddl d0,a0")
    a("\tjra Lnt_out")

    a("| one move forward, from the sums at a6: d5 the target square and d4 the other one, each times 4")
    a("Lnt_step:")
    a("\tmovl (a5),d3")                                 # the move
    a("\tjeq Lnt_pass")
    a("\tmoveq #0,d5")
    a("\tmovw d3,d5")
    a("\tlsrw #5,d5")
    a("\tandw #508,d5")
    a("\tmoveq #0,d4")
    a("\tmovw d3,d4")
    a("\taddw d4,d4")
    a("\taddw d4,d4")
    a("\tandw #508,d4")
    a("\tcmpw #1,d7")
    a("\tjne Lnt_then")
    a("\tlea %d(a4),a0" % (L["B_SQ"] + 3))
    a("\tmoveq #0,d2")
    a("\tmoveb 0(a0,d5),d2")                            # the piece on the target square
    a("Lnt_piece:")
    a("\tmovl d2,d1")                                   # what left the other one: the same, or a pawn
    a("\tandl #%d,d3" % (7 << 14))
    a("\tjeq Lnt_rows")
    a("\tandw #8,d1")
    a("\taddqw #1,d1")
    a("Lnt_rows:")
    for r in ("d1", "d2"):
        a("\taddw %s,%s" % (r, r))
        a("\taddw %s,%s" % (r, r))
    a("\tlea _net_rows,a2")
    a("\tlea _net_square,a3")
    a("\tmovl 0(a2,d2),a0")
    a("\taddl 0(a3,d5),a0")
    a("\tmovl 0(a2,d1),a1")
    a("\taddl 0(a3,d4),a1")
    a("\tmovl 4(a5),d0")                                # the piece taken, 0 for none
    a("\tjne Lnt_take")

    def view(cap):
        """The step itself, to the next ply's place."""
        a("\taddqw #1,d6")
        a("\tmovl d6,d0")
        a("\tandw #%d,d0" % (ring - 1))
        a("\tlslw #%d,d0" % place)
        a("\tlea _net_ring+8,a3")
        a("\taddl d0,a3")
        for b in range(blocks):
            a("\tmoveml (a6)+,#<d0,d1,d2,d3>")
            for op, r in (("addl", "a0"), ("subl", "a1"), ("subl", "a2"))[:2 + cap]:
                for i in range(4):
                    a("\t%s (%s)+,d%d" % (op, r, i))
            a("\tmoveml #<d0,d1,d2,d3>,(a3)")
            if b < blocks - 1:
                a("\tlea 16(a3),a3")

    view(0)
    a("\tbtst #3,1(a5)")
    a("\tjne Lnt_castle")
    a("Lnt_next:")
    a("\tsubqw #1,d7")
    a("\tjeq Lnt_last")
    a("| the place on the way holds now as well: the next record keeps its key; its sums are the next step's start")
    a("Lnt_keep:")
    a("\tlea %d(a5),a5" % undo)
    a("\tlea -%d(a3),a6" % (last + 8))
    a("\tmovl 24(a5),(a6)+")
    a("\tmovl 28(a5),(a6)+")
    a("\tjra Lnt_step")
    a("| a capture: the taken piece d0 stood on the target, or behind it en passant")
    a("Lnt_take:")
    a("\taddw d0,d0")
    a("\taddw d0,d0")
    a("\tmovl 0(a2,d0),a2")
    a("\tbtst #2,1(a5)")
    a("\tjeq Lnt_tsq")
    a("\tandw #%d,d4" % (0x70 * 4))
    a("\tandw #%d,d5" % (7 * 4))
    a("\taddw d4,d5")
    a("Lnt_tsq:")
    a("\taddl 0(a3,d5),a2")
    view(1)
    a("\tsubqw #1,d7")
    a("\tjne Lnt_keep")
    a("Lnt_last:")
    a("\tlea -%d(a3),a0" % last)

    a("| the output from the sums at a0: the side to move's view first")
    a("Lnt_out:")
    a("\tlea _net_product+%d,a1" % (128 * 256 + 128))   # the middle row, the middle sum
    a("\tmovl #-16711936,d6")                          # 0xff00ff00
    a("\tmovw _net_out_bias,d1")
    a("\ttstb %d(a4)" % (L["B_SIDE"] + 3))
    a("\tjne Lnt_black")

    def add(i, r):
        """ADD.W d8(A1,Dr.W),D1 as machine words: the D-NIX assembler writes every index register as a long word, and here
        its upper half is another sum."""
        disp = 2 * i - 128
        a("\t.word 0xd271,0x%04x | addw %d(a1,d%d.w),d1" % (r << 12 | disp & 255, disp, r))

    def half(first):
        """Four sums at a time: a byte in the upper half of a word is its row's offset in the table of products."""
        for i in range(first, first + sums, 4):
            a("\tmovl (a0)+,d0")
            a("\tmovl d0,d2")
            a("\tandl d6,d0")
            a("\teorl d0,d2")
            a("\tlsll #8,d2")
            for k, r in ((2, 0), (3, 2)):
                add(i + k, r)
                a("\tswap d%d" % r)
                add(i + k - 2, r)

    half(0)
    half(sums)
    a("Lnt_done:")
    a("\tasrw #3,d1")
    a("\tmovw d1,d0")
    a("\textl d0")
    a("\tmoveml (a7)+,#<d4,d5,d6,d7,a3,a5,a6>")
    a("\trts")
    a("Lnt_black:")
    a("\tlea %d(a0),a0" % sums)
    half(0)
    a("\tlea -%d(a0),a0" % (2 * sums))
    half(sums)
    a("\tjra Lnt_done")

    a("| a null move: the sums stay")
    a("Lnt_pass:")
    a("\taddqw #1,d6")
    a("\tmovl d6,d0")
    a("\tandw #%d,d0" % (ring - 1))
    a("\tlslw #%d,d0" % place)
    a("\tlea _net_ring+8,a3")
    a("\taddl d0,a3")
    for i in range(4 * blocks):
        a("\tmovl (a6)+,(a3)+")
    a("\tlea -16(a3),a3")
    a("\tjra Lnt_next")
    a("| the piece on the target square, several moves ago")
    a("Lnt_then:")
    a("\tmovl d5,d0")
    a("\tlsrw #2,d0")
    a("\tmovl d0,-(a7)")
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
    a("\tjra Lnt_next")
    return "\n".join(o) + "\n"
