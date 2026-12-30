"""The network's evaluation (c/net.c) for the 68000, written by gen_asm68k.py to m68k/68000/net.s.

Four sums of 8 bits share a long word. What costs time here, and what was done about it (MC68000 User's Manual, rev. 8,
tables 8-1 to 8-11):
  - a position evaluated not long ago is answered from a table (net_memo), before a register is saved;
  - the last step and the output are one pass: a sum is made in a register, goes to its ply's place, and its product is
    looked up from the same register, where two passes would write and read the 32 long words once more. The steps on the
    way there (one in twelve in the middle game) and the output alone are short loops;
  - one set of rows serves both views (c/net.c): the place of a row, counted from the middle of net_in, is a word, and an EOR
    makes the other view's place of it; 49,152 bytes less than both views' rows side by side, for 28 clocks a piece;
  - a ply's key and sums share a place, and the way back to the last place that holds ends at its sums;
  - the output has no test and no multiplication: a table holds clip and product for all 256 values of a sum's byte. A
    row of it takes 256 bytes, so that a byte in the upper half of a word is the row's offset, and the sum's place in the
    row is the displacement. The lower byte of a word gets into the upper half through a word on the stack whose lower
    byte is 0 (MOVE.B and MOVE.W, 16 clocks; a shift by 8 takes 22): 25 clocks a sum;
  - weights that tools/net_order.py has put in order have four units that are silent in most positions in the first long word
    of a view and two such pairs in the second. A byte with bit 7 clear is silent if its offset is 127 or more (quiet() looks), so
    one AND asks four of them: 100 clocks saved for 22, or 18 lost.
With 96 sums a view (net_weights.h with NET_H 96) a byte's displacement does not reach all columns, so the last 32 sums have a table of
their own, net_more. Between its products stand the last 32 weights of the network's rows, at the same place from the middle as the
first 64 have in net_in: so the word that names a row serves both. A place holds White's first 64 sums, Black's, Black's last 32 and White's: from the
second block to the third the view stays, and a turn of it is saved. The third and fourth long word can be asked for silent pairs, too.
Castling, a count from nothing and a piece's kind several moves ago are the C's (net_castle(), net_recount(),
net_piece_then()).

Our own code, MIT licence.
"""
from native000 import memo_place


def piece_taken(a, o, at):
    def taken():
        """a2 the row of the taken piece d0, which stood on the target square or behind it en passant; d5 its place."""
        a("\taddw d0,d0")
        a("\taddw d0,d0")
        a("\tmovw 2(a2,d0),d0")
        a("\tbtst #2,1(a5)")
        t = "Lnt_tsq%d" % len(o)
        a("\tjeq %s" % t)
        a("\tandw #%d,d4" % (0x70 * 4))
        a("\tandw #%d,d5" % (7 * 4))
        a("\taddw d4,d5")
        a("%s:" % t)
        a("\taddw 2(a3,d5),d0")
        a("\tmovw d0,d5")
        at("d5", "a2")

    return taken


def shift(weights):
    """What brings the total of the products to centipawns: 3 bits, or 2 if net_weights.h counts them in quarters (NET_PARTS 4, c/net.c)."""
    if "#define NET_PARTS " not in weights:
        raise SystemExit("net000.py: net_weights.h does not say in what parts of a centipawn it counts (NET_PARTS 8 or 4)")
    parts = int(weights.split("#define NET_PARTS ")[1].split()[0])
    if parts not in (8, 4):
        raise SystemExit("net000.py: NET_PARTS is 8 or 4")
    return 3 if parts == 8 else 2


def quiet(weights):
    """How many of the first units of net_weights.h may be asked by bit 7: 0, 4 or 8, with 96 units also 16. Any weights are right here, in order or not."""
    if "#define NET_QUIET " not in weights:
        return 0
    n = int(weights.split("#define NET_QUIET ")[1].split()[0])
    offsets = [int(x) for x in weights.split("#define NET_OFFSET ")[1].split("\n")[0].split(",")]
    n = next(k for k in ((16, 8, 4, 0) if "#define NET_H 96\n" in weights else (8, 4, 0)) if k <= n and all(x >= 127 for x in offsets[:k]))
    if n and "#define NET_LEAKS " in weights:       # a tail below 0 gives a silent unit a value, which the test would leave out
        views = weights.split("#define NET_LEAKS ")[1].split("#define ")[0].split("{")[1:]
        if len(views) != 2 or any(int(x) for v in views for x in v.split(",")[:n]):
            raise SystemExit("net000.py: NET_QUIET %d, but one of these units has a tail below 0 (NET_LEAKS)" % n)
    for name, bits in (("NET_OUT", 24), ("NET_SLOPES", 24), ("NET_LEAKS", 24), ("NET_TOPS", 16)):    # as c/net.c packs them
        if "#define %s " % name in weights:
            body = weights.split("#define %s " % name)[1].split("#define ")[0].split("#ifdef")[0]
            if any(not -(1 << bits - 1) <= int(x) < 1 << bits - 1 for x in body.replace("{", " ").replace("}", " ").replace("\\", " ").replace(",", " ").split()):
                raise SystemExit("net000.py: a number of %s does not fit into %d bits" % (name, bits))
    return n


def numbers(weights, name):
    """The numbers of an array of net_weights.h, in its order; none if it has no such array."""
    if "#define %s " % name not in weights:
        return []
    body = weights.split("#define %s " % name)[1].split("#define ")[0].split("#ifdef")[0].split("/*")[0]
    return [int(x) for x in body.replace("{", " ").replace("}", " ").replace("\\", " ").replace(",", " ").split()]


WORD = 32768
TOP = 80                                                # NET_TOP in c/net.c


def split(weights):
    """Where last() looks at the total on its way: before the long word it returns. The total is added in 16 bits, and the C takes over
    if it stands at 16,384 or more, or below -16,384, here or at the end (Lnt_wide, Lnt_large). No board gets by, if for either side to move
      - what is added up to here lies within 49,152 either way: it shows itself, wrapped round or not, or it is within 16,384;
      - what is added from here on lies within a word: from within 16,384 it ends within 49,152, and shows itself there.
    Lnt_out looks after each view: there one view, and all of net_more, must each lie within a word. The products are c/net.c's
    (product_column()), each column at its largest and smallest whatever the board. A network that breaks this is refused."""
    sums = int(weights.split("#define NET_H ")[1].split()[0])
    q = int(weights.split("#define NET_Q ")[1].split()[0])
    if "#define NET_SQUARE 1" not in weights or sums < 64:
        raise SystemExit("net000.py: the bounds of the total are written for squared networks of 64 or 96 sums")
    unit = 1024 * q * (8 >> shift(weights))
    out, offset = numbers(weights, "NET_OUT"), numbers(weights, "NET_OFFSET")
    slope, leak, top = (numbers(weights, n) or [0] * 2 * sums for n in ("NET_SLOPES", "NET_LEAKS", "NET_TOPS"))
    assert len(out) == len(slope) == len(leak) == len(top) == 2 * sums and len(offset) == sums

    def column(c):
        values = []
        for k in range(256):
            x = k - offset[c % sums]
            u = min(x, q)
            v = leak[c] * x if x < 0 else out[c] * u * u + slope[c] * u + (top[c] * (min(x, TOP) ** 2 - q * q) if x > q else 0)
            values.append((v + unit // 2) // unit)
        return min(values), max(values)

    ends = [column(c) for c in range(2 * sums)]
    longs = [[sum(e[m] for e in ends[c:c + 4]) for m in (0, 1)] for c in range(0, 2 * sums, 4)]
    view, half = sums // 4, 16
    bias = numbers(weights, "NET_OUT_BIAS")[0] >> 5 - shift(weights)

    def order(black):
        """The long words as a pass adds them, White's view first, but Black's first in net_more."""
        w, b = longs[view * black:][:view], longs[view * (1 - black):][:view]
        return w[:half] + b[:half] + b[half:] + w[half:]

    def fits(part, limit, start=0):
        return start + sum(p[0] for p in part) >= -limit and start + sum(p[1] for p in part) < limit

    orders = [order(0), order(1)]
    for o in orders:
        if not (fits(o[:half], WORD, bias) and fits(o[half:2 * half], WORD) and fits(o[2 * half:], WORD)):
            raise SystemExit("net000.py: a view of this network can leave the 16-bit word by itself")
    good = [n for n in range(1, 2 * half) if all(fits(o[:n], WORD * 3 // 2, bias) and fits(o[n:], WORD) for o in orders)]
    if not good:
        raise SystemExit("net000.py: the total of this network can leave the 16-bit word unseen, wherever it is looked at")
    return good[len(good) // 2]


def text(L, sums=16, ring=32, far=12, late=False, quiet=0, shift=3, look=0):
    assert sums in (16, 32, 64, 96)                     # a row's length is a power of two, for the other view's EOR
    first, more = min(sums, 64), max(sums - 64, 0)      # of a view, in net_in and net_product, and in net_more
    o = []
    a = o.append

    def wide(d):
        """Is the total so large that it may leave, or has left, the word? 18 clocks. d a data register that is free."""
        a("\tmovw d1,%s" % d)
        a("\taddw %s,%s" % (d, d))
        a("\tjvc Lnt_look%d" % len(o))
        a("\tjbsr Lnt_wide")
        a("Lnt_look%d:" % (len(o) - 2))

    blocks = sums // 8                                  # of 16 bytes, both views together
    place = {16: 6, 32: 7, 48: 8, 64: 8, 96: 8}[sums]                        # the shift from a ply to its place
    key, undo = L["B_KEY"], L["UNDO_SIZE"]

    def at(d, r):
        """r the row at place d, a word, from the middle of net_in."""
        a("\tmovw %s,%s" % (d, r))
        a("\taddl #_net_in+%d,%s" % (6 * 64 * first, r))

    def at_more(d, r):
        """The rest of the row at place d."""
        a("\tmovw %s,%s" % (d, r))
        a("\taddl #_net_more+%d,%s" % (512 * 64, r))

    def other(d, r):
        """r the row of the other view, whose place has all bits above the file's inverted."""
        a("\teorw #%d,%s" % (-8 * first, d))
        at(d, r)

    def turn():
        """a5 at the products of the other side's view; with 96 sums the upper half of d7 is for net_more."""
        a("\tlea %d(a5),a5" % (2 * first))
        if more:
            a("\tmovl #%d,d7" % (-128 << 16 | -4 * first & 0xffff))
        else:
            a("\tmovw #%d,d7" % (-4 * first))

    a("| The network's evaluation for the 68000 (c/net.c); written by m68k/gen/net000.py; do not edit.")
    a("| Register entry _net_eval_68k_r (docs/ABI.md): a4 the board, the score back in d0; it changes d0-d3 and a0-a2.")
    a("\t.text")
    a("\t.align 1")
    a("\t.globl _net_eval_68k_r")
    a("_net_eval_68k_r:")
    a("| was the position evaluated not long ago? (net_memo in c/net.c: 6,144 places of 6 bytes, the upper key and the value)")
    a("\tmovw %d(a4),d0" % (key + 2))
    memo_place(a, "d0", "d1", "Lnt_mp")                # then six times the place
    a("\tlea _net_memo,a0")
    a("\taddw d0,a0")
    a("\taddw d0,d0")
    a("\taddw d0,a0")
    a("\tmovl %d(a4),d1" % (key + 4))
    a("\tcmpl (a0)+,d1")
    a("\tjne Lnt_unknown")
    a("\tmovw (a0),d0")
    a("\textl d0")
    a("\trts")
    # Whether the network judges a position at all: not in a search without it (eval_net -1), not with kings and pawns only
    # or a king alone.
    def asked(to, mode):
        if mode:
            a("\ttstb _eval_net")
            a("\tjmi %s" % to)
        a("\ttstw %d(a4)" % (L["B_PHASE"] + 2))
        a("\tjeq %s" % to)
        a("\tmoveq #1,d0")
        a("\tcmpb %d(a4),d0" % (L["B_PCOUNT"] + 3))
        a("\tjeq %s" % to)
        a("\tcmpb %d(a4),d0" % (L["B_PCOUNT"] + 7))
        a("\tjeq %s" % to)

    if late:
        a("| net_peek_68k_r: the evaluation after a plain move or capture that has not been made. d0 the move, a0 its place in the memo with")
        a("| the key there already, a1 the place of the board's own ply, which holds and is not the last of the ring, a2 the two words of the")
        a("| key after the move. The next place gets the sums and the name, as if the move had been made (qsearchtt.s asks whether it may).")
        a("\t.globl _net_peek_68k_r")
        a("_net_peek_68k_r:")
        a("\tmoveml #<a0,d4,d5,d6,d7,a3,a5,a6>,-(a7)")
        a("\tlea 8(a1),a6")
        a("\tlea %d(a1),a3" % (1 << place))
        a("\tmovl (a2)+,(a3)+")
        a("\tmovl (a2),(a3)+")
        a("\tlea %d(a4),a5" % (L["B_SQ"] + 2))
        a("\tmoveq #0,d5")
        a("\tmovw d0,d5")
        a("\tlsrw #5,d5")
        a("\tandw #508,d5")
        a("\tmoveq #127,d4")
        a("\tandw d0,d4")
        a("\taddw d4,d4")
        a("\taddw d4,d4")
        a("\tmoveq #0,d7")
        a("\tmovw 0(a5,d5),d7")
        a("\tmoveq #0,d1")
        a("\tmovw 0(a5,d4),d1")
        a("\taddw d1,d1")
        a("\taddw d1,d1")
        a("\tlea _net_rows,a2")
        a("\tlea _net_square,a5")
        a("\tmovw 2(a2,d1),d2")
        a("\tmovw d2,d3")
        a("\taddw 2(a5,d5),d2")
        a("\taddw 2(a5,d4),d3")
        at("d2", "a0")
        at("d3", "a1")
        a("\tmovw d7,d0")
        a("\tjeq Lnt_pk1")
        a("\taddw d7,d7")
        a("\taddw d7,d7")
        a("\tmovw 2(a2,d7),d7")
        a("\taddw 2(a5,d5),d7")
        a("\tmovw d7,d5")
        at("d5", "a2")
        a("Lnt_pk1:")
        a("\tlea _net_product+%d,a5" % (128 * 256 + 128))   # middle(), the other side to move
        a("\tmoveq #0,d7")
        a("\ttstb %d(a4)" % (L["B_SIDE"] + 3))
        a("\tjne Lnt_pk2")
        turn()
        a("Lnt_pk2:")
        a("\tmovw _net_out_bias,d1")
        a("\tclrw -(a7)")
        if quiet:
            a("\tmovl #0x80808080,d6")
        a("\ttstw d0")
        a("\tjeq Lnt_pass_on")
        a("\tjra Lnt_takes_on")
        a("Lnt_go:")
        a("\tjra Lnt_slow")
        a("Lnt_hand_on:")
        a("\tmoveml (a7)+,#<a0,d4,d5,d6,d7,a3,a5,a6>")
        a("\tjra Lnt_left")
    a("Lnt_unknown:")
    a("\tmovl d1,-(a0)")                                # the value follows at Lnt_done
    if not late:
        asked("Lnt_left", False)
    a("\tmoveml #<a0,d4,d5,d6,d7,a3,a5,a6>,-(a7)")
    if late:
        # Nine evaluations in ten: the ply before holds, and one move without castling or promotion lies between. The board
        # carries the place of its undo record, and nothing is asked twice; anything else starts anew at Lnt_slow.
        a("| the usual case: one plain move after a place that holds. a5 its undo record, a6 the place before, d6 our own. A place holds")
        a("| only a position that the network judges, in a search with it (Lnt_new, Lnt_nameless, net_prepare()); only a capture can end")
        a("| that. The upper key alone is compared, as in the memo. Every 32nd ply, whose place before is the last one, goes the slow way.")
        assert ring == 32 and place == 8
        a("\tmovb %d(a4),-(a7)" % (L["B_PLY"] + 3))      # the ply's byte as the upper one of a word: 256 times the ply
        a("\tmovw (a7)+,d0")
        a("\tandw #%d,d0" % ((ring - 1) << place))
        a("\tjeq Lnt_go")
        a("\tlea _net_ring,a0")
        a("\taddw d0,a0")
        a("\tlea -%d(a0),a6" % (1 << place))
        a("\tmovl a4,a5")
        a("\taddl %d(a4),a5" % L["B_UNDO"])
        a("\tlea -%d(a5),a5" % undo)
        a("\tmovl 28(a5),d0")
        a("\tcmpl 4(a6),d0")
        a("\tjne Lnt_go")
        a("\taddql #8,a6")
        a("\tmovl (a5),d3")
        a("\tjeq Lnt_go")
        a("\tmovl d3,d1")
        a("\tandl #%d,d1" % (7 << 14 | 4 << 17))
        a("\tjne Lnt_go")
        a("\tmovl 4(a5),d7")                             # the man taken
        a("\tjeq Lnt_same")
        asked("Lnt_hand_on", False)
        a("Lnt_same:")
        a("\tmovl %d(a4),(a0)+" % key)
        a("\tmovl %d(a4),(a0)+" % (key + 4))
        a("\tmovl a0,d6")
        a("\tmoveq #0,d5")
        a("\tmovw d3,d5")
        a("\tlsrw #5,d5")
        a("\tandw #508,d5")
        a("\tmoveq #0,d4")
        a("\tmovw d3,d4")
        a("\taddw d4,d4")
        a("\taddw d4,d4")
        a("\tandw #508,d4")
        a("\tlea %d(a4),a0" % (L["B_SQ"] + 3))
        a("\tmoveq #0,d2")
        a("\tmoveb 0(a0,d5),d2")
        a("\taddw d2,d2")
        a("\taddw d2,d2")
        a("\tlea _net_rows,a2")
        a("\tlea _net_square,a3")
        a("\tmovw 2(a2,d2),d2")
        a("\tmovw d2,d3")
        a("\taddw 2(a3,d5),d2")
        a("\taddw 2(a3,d4),d3")
        at("d2", "a0")
        at("d3", "a1")
        a("\tmovl d7,d0")
        a("\tjne Lnt_ftake")
        a("\tmovl d6,a3")
        a("\tjra Lnt_plain")
        taken = piece_taken(a, o, at)
        a("Lnt_ftake:")
        taken()
        a("\tmovl d6,a3")
        a("\tjra Lnt_capture")
        a("Lnt_slow:")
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
    if late:
        asked("Lnt_hand_on", True)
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
    a("\tmovw 2(a2,d2),d2")                              # d2, d3 the rows' places from the middle of net_in, a0, a1 the rows
    a("\taddw 2(a3,d5),d2")
    a("\tmovw 2(a2,d1),d3")
    a("\taddw 2(a3,d4),d3")
    at("d2", "a0")
    at("d3", "a1")
    a("\tcmpw #1,d7")                                   # the last step, and no castling: the output with it
    a("\tjne Lnt_walk")
    a("\tbtst #3,1(a5)")
    a("\tjne Lnt_walk")
    a("\tmovl 4(a5),d0")                                # the piece taken, 0 for none
    a("\tjne Lnt_take")

    taken = piece_taken(a, o, at)

    def target():
        """a3 the sums of the next ply's place."""
        a("\taddqw #1,d6")
        a("\tmovl d6,d0")
        a("\tandw #%d,d0" % (ring - 1))
        a("\tlslw #%d,d0" % place)
        a("\tlea _net_ring+8,a3")
        a("\taddl d0,a3")

    def middle():
        """a5 the table of products at its middle row, for the first sum in memory; d7 what goes on it between the views:
        the side to move's view has the first half of the columns, and White's view the first half of the sums."""
        t = "Lnt_white%d" % len(o)
        a("\tlea _net_product+%d,a5" % (128 * 256 + 128))
        a("\tmoveq #0,d7")
        a("\ttstb %d(a4)" % (L["B_SIDE"] + 3))
        a("\tjeq %s" % t)
        turn()
        a("%s:" % t)
        a("\tmovw _net_out_bias,d1")
        a("\tclrw -(a7)")                               # its upper byte takes a sum, its lower one stays 0

    def to_more(disp):
        """a5 at net_more's products of Black's view for the displacements from disp on. White to move: Black's are the other side's, 128
        bytes behind the side to move's."""
        a("\tlea _net_more+%d,a5" % (128 * 256 + 128 + 32 - disp))
        a("\tswap d7")
        a("\taddw d7,a5")
        a("\tswap d7")

    def products(disp0, ask=""):
        """The products of the four sums in d0, the first of them at disp0(a5) in its row, onto d1. ADD.W d8(A5,Dr.W),D1 as machine words:
        the D-NIX assembler writes every index register as a long word, and here its upper half is another sum. A byte
        gets into the upper half of a word through memory: 16 clocks, a shift by 8 takes 22. In the last step (d6 the bits 7)
        the units that are mostly silent are asked first: ask is "four" or "pairs"."""
        n = len(o)
        if ask == "four":
            a("\tmovl d0,d4")
            a("\tandl d6,d4")
            a("\tjeq Lnt_quiet%d" % n)
        for k in (3, 1):
            if ask == "pairs":
                a("\tmovw d0,d4")
                a("\tandw d6,d4")
                a("\tjeq Lnt_quiet%d_%d" % (n, k))
            a("\tmoveb d0,(a7)")
            a("\tmovw (a7),d4")
            a("\tclrb d0")
            for q, reg in ((k, 4), (k - 1, 0)):
                disp = disp0 + 2 * q
                a("\t.word 0xd275,0x%04x | addw %d(a5,d%d.w),d1" % (reg << 12 | disp & 255, disp, reg))
            if ask == "pairs":
                a("Lnt_quiet%d_%d:" % (n, k))
            if k == 3:
                a("\tswap d0")
        if ask == "four":
            a("Lnt_quiet%d:" % n)

    def asked_in(k):
        """How the sums k to k + 3 of a view are asked: one long word of four and one of pairs, or with 96 sums two of each."""
        kinds = ("four", "four", "pairs", "pairs") if more else ("four", "pairs")
        return kinds[k // 4] if k < quiet else ""

    def last(cap):
        """The last step and the output in one pass: a sum is in a register once, and goes from there to its place too."""
        target()
        a("Lnt_%s:" % ("plain", "capture")[cap])
        middle()
        if quiet:
            a("\tmovl #0x80808080,d6")
        if late:
            a("Lnt_%s_on:" % ("pass", "takes")[cap])
        on_off = (("d2", "a0"), ("d3", "a1"), ("d5", "a2"))[:2 + cap]
        for i in range(0, 2 * sums, 4):
            disp, k = 2 * i - 128, i % first            # its place in the row, and the sum's number in its view
            if look and i == 4 * look:
                wide("d0")
            if i == first:
                a("\taddw d7,a5")
                for d, r in on_off:
                    other(d, r)
            if i >= 2 * first:                          # two groups of 16 products, 32 bytes of weights between them
                j = i - 2 * first
                k = first + j % more
                disp = 2 * (j % more) + j % more // 16 * 32 - (128 if j >= more else 0)
                if j == 0:
                    to_more(0)
                    for d, r in on_off:
                        at_more(d, r)
                if j == more:                           # White's: 128 bytes the other way, which the displacement holds for White to move
                    a("\tsubw d7,a5")
                    for d, r in on_off:
                        a("\teorw #%d,%s" % (-8 * first, d))
                        at_more(d, r)
            a("\tmovl (a6)+,d0")
            a("\taddl (a0)+,d0")
            a("\tsubl (a1)+,d0")
            if cap:
                a("\tsubl (a2)+,d0")
            a("\tmovl d0,(a3)+")
            products(disp, asked_in(k))
        a("\tjra Lnt_done")

    last(0)
    a("Lnt_take:")
    taken()
    last(1)

    a("| a step on the way (one of twelve in the middle game), or castling: the sums alone")
    a("Lnt_walk:")
    a("\tmovl 4(a5),d0")
    a("\tjne Lnt_wtake")
    for cap in (0, 1):
        if cap:
            a("Lnt_wtake:")
            taken()
        target()
        a("\tmovw d3,-(a7)")
        a("\tmovw d2,-(a7)")
        for v in "wbxy" if more else "wb":
            on_off = (("d2", "a0"), ("d3", "a1"), ("d5", "a2"))[:2 + cap]
            if v == "b" and not more:
                a("\tmovw (a7)+,d2")
                a("\tmovw (a7)+,d3")
            elif v != "w":                              # with 96 sums the words stay on the stack to the last block, White's view
                a("\tmovw (a7)%s,d2" % ("+" if v == "y" else ""))
                a("\tmovw %s,d3" % ("(a7)+" if v == "y" else "2(a7)"))
            if v == "b":
                for d, r in on_off:
                    other(d, r)
            if v in "xy":
                for d, r in on_off:
                    if (d != "d5") == (v == "x"):       # d5 has Black's view from the block before; d2 and d3 come from the stack in White's
                        a("\teorw #%d,%s" % (-8 * first, d))
                    at_more(d, r)
            a("\tmoveq #%d,d4" % ((first if v in "wb" else more) // 16 - 1))
            a("Lnt_%s%d:" % (v, cap))
            a("\tmoveml (a6)+,#<d0,d1,d2,d3>")
            for op, reg in (("addl", "a0"), ("subl", "a1"), ("subl", "a2"))[:2 + cap]:
                for i in range(4):
                    a("\t%s (%s)+,d%d" % (op, reg, i))
            a("\tmoveml #<d0,d1,d2,d3>,(a3)")
            a("\tlea 16(a3),a3")
            a("\tdbra d4,Lnt_%s%d" % (v, cap))
        if not cap:
            a("\tbtst #3,1(a5)")
            a("\tjne Lnt_castle")
            a("\tjra Lnt_next")
    a("Lnt_next:")
    a("\tsubqw #1,d7")
    a("\tjeq Lnt_last")
    a("| the place on the way holds now as well: the next record keeps its key; its sums are the next step's start")
    a("\tlea %d(a5),a5" % undo)
    a("\tlea -%d(a3),a6" % (2 * sums + 8))
    if late:
        # The short way asks nothing after a quiet move, so a place must not name an ending of kings and pawns, which a promotion
        # further on this way has ended. Each of the d7 moves left brings 4 of the phase at the most.
        a("\tmovl d7,d0")
        a("\taddw d0,d0")
        a("\taddw d0,d0")
        a("\tcmpw %d(a4),d0" % (L["B_PHASE"] + 2))
        a("\tjcc Lnt_ahead")
        a("Lnt_name:")
    a("\tmovl 24(a5),(a6)+")
    a("\tmovl 28(a5),(a6)+")
    a("\tjra Lnt_step")
    if late:
        a("| few pieces: does one of the d7 moves from here on (a5 the first) promote? Then this may be an ending of kings and pawns,")
        a("| and its place gets no name")
        a("Lnt_ahead:")
        a("\tmovl a5,a0")
        a("\tmovw d7,d1")
        a("\tsubqw #1,d1")
        a("Lnt_look:")
        a("\tmovl (a0),d0")
        a("\tandl #%d,d0" % (7 << 14))
        a("\tjne Lnt_nameless")
        a("\tlea %d(a0),a0" % undo)
        a("\tdbra d1,Lnt_look")
        a("\tjra Lnt_name")
        a("Lnt_nameless:")
        a("\tclrl (a6)+")
        a("\tclrl (a6)+")
        a("\tjra Lnt_step")
    a("Lnt_last:")
    a("\tlea -%d(a3),a0" % (2 * sums))

    a("| the output alone, from the sums at a0: after castling, a null move or a count, or where the ply's place holds")
    a("Lnt_out:")
    middle()
    a("\tmoveq #1,d3")
    a("Lnt_view:")
    a("\tmoveq #%d,d2" % (first // 4 - 1))
    a("Lnt_four:")
    a("\tmovl (a0)+,d0")
    products(-128)
    a("\taddqw #8,a5")
    a("\tdbra d2,Lnt_four")
    a("\taddw d7,a5")
    if look:
        wide("d0")
    a("\tdbra d3,Lnt_view")
    if more:
        to_more(-128)
        a("\tmoveq #1,d3")
        a("Lnt_mview:")
        a("\tmoveq #1,d2")
        a("Lnt_mgroup:")
        a("\tmoveq #3,d5")
        a("Lnt_mfour:")
        a("\tmovl (a0)+,d0")
        products(-128)
        a("\taddqw #8,a5")
        a("\tdbra d5,Lnt_mfour")
        a("\tlea 32(a5),a5")
        a("\tdbra d2,Lnt_mgroup")
        a("\tlea -256(a5),a5")
        a("\tsubw d7,a5")
        a("\tdbra d3,Lnt_mview")
    a("Lnt_done:")
    a("\tmovw d1,d0")
    if look:
        a("\taddw d1,d1")                               # V: the total is 16,384 or more, or below -16,384
        a("\tjvs Lnt_large")
    a("\tasrw #%d,d0" % shift)
    a("\textl d0")
    a("\taddqw #2,a7")
    a("\tmoveml (a7)+,#<a0,d4,d5,d6,d7,a3,a5,a6>")
    a("\tmovw d0,4(a0)")
    a("\trts")
    if look:
        a("| a large total may have left the word: c/net.c adds it once more in 32 bits. The key in the memo says whose value this is.")
        a("Lnt_large:")
        a("\taddqw #2,a7")
        a("\tmoveml (a7)+,#<a0,d4,d5,d6,d7,a3,a5,a6>")
        a("Lnt_again:")
        a("\tmovl a0,-(a7)")
        a("\tmovl (a0),-(a7)")
        a("\tmovl a4,-(a7)")
        a("\tjbsr _net_large")
        a("\taddql #8,a7")
        a("\tmovl (a7)+,a0")
        a("\tmovw d0,4(a0)")
        a("\trts")
        a("| Seen on the way: the pass goes on, for the sums' sake, and returns to Lnt_seen. 38(a7): behind the caller's place here, the")
        a("| scratch word and the eight registers.")
        a("Lnt_wide:")
        a("\tcmpl #Lnt_seen,38(a7)")
        a("\tjeq Lnt_wide_on")
        a("\tmovl 38(a7),_net_back")
        a("\tmovl #Lnt_seen,38(a7)")
        a("Lnt_wide_on:")
        a("\trts")
        a("Lnt_seen:")
        a("\tmovl _net_back,-(a7)")
        a("\tjra Lnt_again")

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
    # c/net.c, bare_pawns(): the hand-set evaluation, halved with pawns against a king alone (option BarePawns)
    a("| the hand-set evaluation, its material and piece-square sums counted first: make_move() may not have kept them")
    a("| (WILLI_LATE_SUMS). d0 the square, then 16 * the square; d1 the piece << 11, then its record; d2 mg, d3 eg")
    a("Lnt_left:")
    a("\tmovl a0,-(a7)")
    a("\tjbsr Lnt_kind")
    a("\tmovl (a7)+,a0")
    a("\tmovw d0,4(a0)")
    a("\trts")
    a("\t.globl _net_hand_68k_r")
    a("_net_hand_68k_r:                        | from evaluate.s: a search without the network (net_prepare())")
    a("Lnt_kind:")
    a("\ttstw %d(a4)" % (L["B_PHASE"] + 2))
    a("\tjeq Lnt_pawns")
    a("Lnt_hand:")
    a("\tmovl d4,-(a7)")
    a("\tmoveq #0,d2")
    a("\tmoveq #0,d3")
    a("\tlea %d(a4),a1" % (L["B_SQ"] + 2))
    a("\tlea _piece_sq+8,a2")
    for c in range(2):
        a("\tlea %d(a4),a0" % (L["B_PLIST"] + 64 * c))
        a("\tmovw %d(a4),d4" % (L["B_PCOUNT"] + 4 * c + 2))
        a("\tsubqw #1,d4")
        a("Lnt_man%d:" % c)
        a("\tmovl (a0)+,d0")
        a("\taddw d0,d0")
        a("\taddw d0,d0")
        a("\tmovw 0(a1,d0),d1")
        a("\trorw #5,d1")
        a("\taddw d0,d0")
        a("\taddw d0,d0")
        a("\taddw d0,d1")
        a("\taddl 0(a2,d1.w),d2")
        a("\taddl 4(a2,d1.w),d3")
        a("\tdbra d4,Lnt_man%d" % c)
    a("\tmovl d2,%d(a4)" % L["B_PSQ"])
    a("\tmovl d3,%d(a4)" % (L["B_PSQ"] + 4))
    a("\tmovl (a7)+,d4")
    a("\tjra _evaluate_hand_68k_r")
    a("Lnt_pawns:")
    a("\tmoveq #1,d0")
    a("\tcmpb %d(a4),d0" % (L["B_PCOUNT"] + 3))
    a("\tjeq Lnt_pawns_bare")
    a("\tcmpb %d(a4),d0" % (L["B_PCOUNT"] + 7))
    a("\tjne Lnt_hand")
    a("Lnt_pawns_bare:")
    a("\ttstl _eval_bare_pawns")
    a("\tjeq Lnt_hand")
    a("\tjbsr Lnt_hand")
    a("\ttstl d0")                                     # half of it, towards 0 as the C divides
    a("\tjpl Lnt_half")
    a("\taddql #1,d0")
    a("Lnt_half:")
    a("\tasrl #1,d0")
    a("\trts")
    return "\n".join(o) + "\n"
