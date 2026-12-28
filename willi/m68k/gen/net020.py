"""The network's last step and output in one pass for the 68020 to 68040, written by gen_asm68k.py to m68k/68020-030/net.s and
m68k/68020-040/net.s. The rest of the evaluation stays in C (c/net.c, net_value()): the table of values, the way back to a
place that holds, the steps on the way there and castling.

Four sums of 8 bits share a long word. A new sum is made in a register, goes to its place, and gives its products from the same
register. A row of the table of products takes 256 bytes, so that a sum's byte in the upper half of a word is the row's offset:
CLR.B leaves it there for the first byte of a word, LSL.W #8 brings the second one there. A scaled index would want the
byte alone in a register, by a bit field instruction of 8 clocks.

The loops are short on purpose. The 68020 and 68030 have 256 bytes of instruction cache (MC68030 User's Manual, 3rd ed.,
section 6.1), so a pass written out in full would be fetched from memory at every evaluation; two long words a round fit
with both forms of the loop. The 68040's cache holds 4 KB, and four long words a round spare it some branches.

Our own code, MIT licence.
"""


def text(sums, unroll, shift=3):
    o = []
    a = o.append
    assert sums % (4 * unroll) == 0 and 8 * unroll <= 128
    a("| net_pass_68k(to, from, rows, black): c/net.c, net_value(); written by m68k/gen/net020.py; do not edit.")
    a("| a3 the new sums, a6 the old ones, a4 the rows' addresses, a0 a1 a2 the rows of the piece on its new square, on its old")
    a("| one, and of the piece taken; a5 the table of products at the middle row and the next sum's column; d1 the total.")
    a("\t.text")
    a("\t.align 1")
    a("\t.globl _net_pass_68k")
    a("_net_pass_68k:")
    a("\tmoveml #0x383e,sp@-")                          # d2-d4, a2-a6
    a("\tmovel sp@(36),a3")
    a("\tmovel sp@(40),a6")
    a("\tmovel sp@(44),a4")
    a("\tlea _net_product+%d,a5" % (128 * 256))
    a("\ttstl sp@(48)")
    a("\tjeq Lnp_first")
    a("\tlea a5@(%d),a5" % (2 * sums))                  # White's sums are the other side's: the second half of the columns
    a("Lnp_first:")
    a("\tmovew _net_out_bias,d1")
    a("\tmoveq #1,d2")
    a("Lnp_view:")
    a("\tmovel a4@+,a0")
    a("\tmovel a4@+,a1")
    a("\tmoveq #%d,d3" % (sums // (4 * unroll) - 1))
    a("\tmovel a4@+,d0")
    a("\tjne Lnp_taken")
    for cap in (0, 1):
        if cap:
            a("Lnp_taken:")
            a("\tmovel d0,a2")
        a("Lnp_loop%d:" % cap)
        for k in range(unroll):
            a("\tmovel a6@+,d0")
            a("\taddl a0@+,d0")
            a("\tsubl a1@+,d0")
            if cap:
                a("\tsubl a2@+,d0")
            a("\tmovel d0,a3@+")
            for half in (4, 0):                         # the lower word first: the sums 2 and 3 of the four
                a("\tmovew d0,d4")
                a("\tclrb d4")
                a("\tlslw #8,d0")
                a("\taddw a5@(%d,d4:w),d1" % (8 * k + half))
                a("\taddw a5@(%d,d0:w),d1" % (8 * k + half + 2))
                if half:
                    a("\tswap d0")
        a("\tlea a5@(%d),a5" % (8 * unroll))
        a("\tdbra d3,Lnp_loop%d" % cap)
        if not cap:
            a("\tjra Lnp_seen")
    a("Lnp_seen:")
    a("\ttstl sp@(48)")
    a("\tjeq Lnp_next")
    a("\tlea a5@(%d),a5" % (-4 * sums))
    a("Lnp_next:")
    a("\tdbra d2,Lnp_view")
    a("\tasrw #%d,d1" % shift)
    a("\tmovew d1,d0")
    a("\textl d0")
    a("\tmoveml sp@+,#0x7c1c")
    a("\trts")
    return "\n".join(o) + "\n"
