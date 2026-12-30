"""The main search below the root for the 68000 (26 Dec 2026), in the D-NIX assembler's syntax.

search.c search() is the reference. Nearly all nodes of the tree have a null window (beta = alpha + 1), and in such a node
much of the C asks for nothing: alpha never moves (a value above it is a cut-off), no line is kept, and the parent reads
none, for a child that fails low has none. The few open nodes, with a wider window, have a head of their own (Lsp) and share
the moves: OPEN is -1 for them, and LEGAL starts there, so that the count of the first move, which alone is searched with the
whole window at once, comes out as 0 without a question asked in the other nodes. The options are the constants of the program (WILLI_FIXED_OPTIONS), so the
routine is only for a program that has them, with WILLI_LATE_SUMS; search.c checks the constants at start-up
(search_layout_ok()). The root stays in the C.

Our own code, MIT licence.
"""
from native000 import memo_place, B_PHASE, B_COUNT, B_KING, B_SIDE, B_SQ, DIAG, HEAD, KNIGHT, LINE

B_CASTLE, B_EP, B_FIFTY, B_KEY_LO, B_KEY_HI, B_PCOUNT, B_PLY = 1560, 1564, 1568, 1572, 1576, 1040, 1672
UNDO = 60
PD_BEST, PD_MOVE = 8, 12                            # search.c PlyData; its killers stand before
MB, MATE, MAX_PLY = 29000, 30000, 128
NONE = 0x7fff
# the constants of tune.h with NetMargins, by the names there; search.c compares them
TUNED = {"RFP": 46, "RFPD": 6, "RFW": 0, "RFPE": 0, "TMR": 1, "NVU": 5, "NVD": 8, "FUT1": 26, "FUT2": 240, "LMP1": 8, "LMP2": 6, "LMP3": 10, "LMP4": 10, "RAZ": 145, "RAZD": 3,
         "NULLR": 3, "NULLE": 200, "NULLD": 2, "LMRD": 3, "LMRM": 3, "HLMR": 2200}

# the frame
LEGAL, FLAGS, CHILD, EXT, FAILH, EVAL, STATIC, LMPC, REDM, LEFT, SORTED, RED, CHECKS, PRUNED, INCHECK, OPEN, BETA, ALPHA0, LAST, SCAN, ASKS, _ = range(0, 44, 2)
TT0, TTM, K1, K2, CM, SLOT, BESTM, TRIEDP, CONT, NBAD, NUND, ROW = range(44, 92, 4)
TH = 92                                             # Threats: n, sq[16], nullthreat, known
TH_NULL, TH_KNOWN = TH + 68, TH + 72
CI = TH + 76
MOVES = CI + 76
SCORES, ASIDE, TRIED = MOVES + 1024, MOVES + 2048, MOVES + 3072
FRAME = TRIED + 1024


BEFORE = True                                       # the table and the network are asked before a move is made (Lse_before)


def before(a):
    """Does the node after a move end at the table or at reverse futility? Then the move need not be made. What Lse asks at its head, in the same
    order, for a node with a null window; whatever is not plain goes the old way, which starts from nothing, so an answer here only saves time."""
    NEXT, BOUND = (12, 4) if TT12 else (16, 13)
    KHI, DEPTH, HERE = 4, 8, 10
    a("| Lse_before: the node after the plain move d0, which gives no check and has NOT been made: d1 its depth, 1 to %d. It comes back" % TUNED["RFPD"])
    a("| one word further with the value in d0, the node counted, or else with nothing done but the")
    a("| memo and the next place of the ring filled. Changes d0-d3 and a0-a2.")
    a("Lse_before:", "movw d1,-(a7)", "subql #8,a7")
    a("movl d0,d1", "andl #0x%x,d1" % (0x3fc000 & ~(1 << 17)), "jne Lsb_no")
    a("moveq #127,d1", "andw d0,d1", "addw d1,d1", "addw d1,d1", "moveq #0,d2", "movw d0,d2", "lsrw #5,d2", "andw #0x1fc,d2")
    a("moveq #0,d3", "movw 2(a3,d1),d3", "moveq #0,d0", "movw 2(a3,d2),d0")     # the man, his victim or 0
    a("tstw %d(a4)" % (B_CASTLE + 2), "jne Lsb_rights")
    # the key after the move, as in qsearch_child_68k_r: d1 its lower word, d3 the upper one
    a("Lsb_key:", "rorw #5,d3", "lea _piece_sq,a1", "addw d2,d2", "addw d2,d2", "addw d1,d1", "addw d1,d1")
    a("movl a1,a0", "addl d3,a1", "lea 0(a1,d2),a2", "addl d1,a1", "movl %d(a4),d1" % B_KEY_LO, "tstw d0", "jeq Lsb_quiet")
    a("rorw #5,d0", "addl d0,a0", "addl d2,a0", "movl (a0)+,d3", "eorl d3,d1", "movl (a0),d0", "Lsb_quiet:")
    for x in ("(a1)+", "(a2)+", "_z_side_lo"):
        a("movl %s,d3" % x, "eorl d3,d1")
    a("movl %d(a4),d3" % B_KEY_HI, "eorl d0,d3")
    for x in ("(a1)+", "(a2)+", "_z_side_hi"):
        a("movl %s,d2" % x, "eorl d2,d3")
    a("cmpw #127,%d(a4)" % (B_EP + 2), "jne Lsb_ep")
    a("Lsb_known:", "movl d1,(a7)", "movl d3,%d(a7)" % KHI)
    a("andl _tt_mask,d1", "lsll #%d,d1" % (3 if TT12 else 5), "movl _tt_table,a0", "addl d1,a0", *["addl d1,d1", "addl d1,a0"] * TT12)
    a("cmpl (a0),d3", "jeq Lsb_p0", "Lsb_p1:", "lea %d(a0),a0" % NEXT, "cmpl (a0),d3", "jne Lsb_miss", "tstb %d(a0)" % BOUND, "jne Lsb_hit")
    a("Lsb_miss:", "movw 2(a7),d1")
    memo_place(lambda x: a(x.strip()), "d1", "d0", "Lsb_mp")
    a("lea _net_memo,a0", "addw d1,a0", "addw d1,d1", "addw d1,a0", "cmpl (a0)+,d3", "jne Lsb_net", "movw (a0),d0")
    # reverse futility: the evaluation d0 less the margin above the child's alpha, -1 - d4
    a("Lsb_val:", "movw %d(a7),d1" % DEPTH, "addw d1,d1", "lea Lse_rfp,a0", "movw d0,d2", "subw 0(a0,d1.w),d2", "movw d4,d1", "notw d1", "cmpw d1,d2", "jle Lsb_no")
    # what is rare is asked last: the clock, the end of the stack or of the plies, a mate in sight, fifty moves
    a("Lsb_yes:", "movw d0,d3", "extl d3")
    a("cmpb #0xf7,_node_tick", "jhi Lsb_no")        # the clock is due
    a("cmpw #%d,d7" % (MAX_PLY - 6), "jge Lsb_no")
    a("lea %d(a7),a0" % -(FRAME + 32), "cmpl _search_stack_floor,a0", "jcs Lsb_no")
    a("movw d4,d1", "addw #%d,d1" % (MB - 2), "cmpw #%d,d1" % (2 * (MB - 2)), "jhi Lsb_no")
    a("cmpw #98,%d(a4)" % (B_FIFTY + 2), "jcc Lsb_no")
    # is it a repetition? As at Lse_still, one ply further on
    a("movl PD(a6),d0".replace("PD", str(PD_MOVE)), "btst #17,d0", "jne Lsb_new", "movw %d(a4),d0" % (B_FIFTY + 2), "cmpw #3,d0", "jcs Lsb_new")
    a("movw %d(a4),d1" % (B_PLY + 2), "cmpw d1,d0", "jls Lsb_y1", "movw d1,d0", "Lsb_y1:", "subqw #3,d0", "jcs Lsb_new", "lsrw #1,d0")
    a("movl a4,a0", "addl %d(a4),a0" % B_COUNT, "lea %d(a0),a0" % (24 - 3 * UNDO), "movl (a7),d1", "movl %d(a7),d2" % KHI)
    a("Lsb_y2:", "cmpl (a0),d1", "jeq Lsb_y4", "Lsb_y3:", "lea %d(a0),a0" % (-2 * UNDO), "dbra d0,Lsb_y2", "jra Lsb_new")
    a("Lsb_y4:", "cmpl 4(a0),d2", "jne Lsb_y3")
    a("Lsb_no:", "lea %d(a7),a7" % HERE, "rts")
    a("Lsb_new:", "movl d3,d0", "addqb #8,_node_tick", "lea %d(a7),a7" % HERE, "addql #2,(a7)", "rts")
    a("Lsb_p0:", "tstb %d(a0)" % BOUND, "jeq Lsb_p1")
    a("Lsb_hit:", "movw 8(a0),d0", "movw d0,d1", "addw #%d,d1" % (MB - 1), "cmpw #%d,d1" % (2 * (MB - 1)), "jhi Lsb_no")
    a(*(("moveq #0,d2", "movb 4(a0),d2", "moveq #3,d1", "andb d2,d1", "lsrw #2,d2") if TT12 else ("movb 13(a0),d1", "moveq #0,d2", "movb 12(a0),d2")))
    a("movw d4,d3", "notw d3", "cmpw %d(a7),d2" % DEPTH, "jlt Lsb_shal")
    a("cmpb #2,d1", "jgt Lsb_cut", "jeq Lsb_low", "cmpw d3,d0", "jgt Lsb_shal")
    a("Lsb_cut:", "movl 4(a0),d1", *(["andl #0x1fffff,d1"] if TT12 else []))
    a("movl d1,%d(a6)" % (16 + PD_BEST), "jra Lsb_yes", "Lsb_low:", "cmpw d3,d0", "jgt Lsb_cut")
    a("Lsb_shal:", "movw 10(a0),d2", "subqb #2,d1", "jgt Lsb_stat", "jeq Lsb_elow", "cmpw d2,d0", "jlt Lsb_val", "Lsb_stat:", "movw d2,d0", "jra Lsb_val")
    a("Lsb_elow:", "cmpw d2,d0", "jgt Lsb_val", "movw d2,d0", "jra Lsb_val")
    # the network's value, one step from the place of the board's own ply (qsearch_child_68k_r says what must hold)
    a("Lsb_net:", "movb %d(a4),-(a7)" % (B_PLY + 3), "movw (a7)+,d1", "andw #0x1f00,d1", "cmpw #0x1f00,d1", "jeq Lsb_no", "lea _net_ring,a1", "addw d1,a1")
    a("movl %d(a4),d2" % B_KEY_HI, "cmpl 4(a1),d2", "jne Lsb_no", "movl %d(a6),d0" % PD_MOVE, "btst #17,d0", "jeq Lsb_ask")
    a("cmpw #4,%d(a4)" % (B_PHASE + 2), "jls Lsb_no", "movw %d(a4),d1" % (B_PCOUNT + 6), "tstb %d(a4)" % (B_SIDE + 3), "jeq Lsb_w", "movw %d(a4),d1" % (B_PCOUNT + 2))
    a("Lsb_w:", "cmpw #2,d1", "jls Lsb_no", "Lsb_ask:", "movl d3,-(a0)", "movl a7,a2", "jbsr _net_peek_68k_r", "jra Lsb_val")
    a("Lsb_ep:", "moveq #7,d0", "andw %d(a4),d0" % (B_EP + 2), "addw d0,d0", "addw d0,d0")
    for x, k in (("lo", "d1"), ("hi", "d3")):
        a("lea _z_ep_%s,a0" % x, "movl 0(a0,d0),d2", "eorl d2,%s" % k)
    a("jra Lsb_known")
    a("Lsb_rights:", "btst #2,d3", "jeq Lsb_r1", "btst #0,d3", "jeq Lsb_r2", "Lsb_r1:", "btst #2,d0", "jeq Lsb_key", "btst #0,d0", "jne Lsb_key")
    a("Lsb_r2:", "lea _castle_mask,a0", "exg d3,a1", "movw %d(a4),d3" % (B_CASTLE + 2), "andw 2(a0,d1),d3", "andw 2(a0,d2),d3", "cmpw %d(a4),d3" % (B_CASTLE + 2))
    a("exg d3,a1", "jeq Lsb_key", "jra Lsb_no")


def genquiets():
    """gen_quiets_68k(): the quiet stage's list in one pass over the men."""
    L = []

    def a(*lines):
        for x in lines:
            L.append(x if x.endswith(":") or x.startswith("|") else "\t" + x)

    S = B_SQ + 2                                    # a4: the low word of the cell of a1
    CASTLE, PLIST, PIDX = 1560, 912, 1048
    SEG, LIST, ARG = 0, 4, 8 + 44 + 4
    b, ci, moves, tried, hist = (ARG + 4 * n for n in range(5))
    a(HEAD)
    a("| gen_quiets_68k(b, ci, moves, tried, hist): for a side not in check, what gen_legal_ci() and then pick_quiets_c()")
    a("| (search.c) leave, the same moves in the same order: the legal quiet moves but the four of tried[], each with the entry")
    a("| of hist[16][128] for its piece and target 1,024 bytes behind it. The count, or -1 with a pawn before its promotion.")
    a("| Of most men every move stands. Those that ask for more, the king, pinned men and those of tried[], have a bit in")
    a("| the low half of d7, the pinned also in the high half (the steps of the king are asked for at once, king_steps_68k_r); it is shifted by one a man, which brings the second")
    a("| bit to bit 15 when the first has left. Their moves are looked over once more (Lgq_seg).")
    a("| a0 the cell on a ray, a1 moves out, a2 the men, a3 the cell of the man, a4 the cell of a1, a5 scores out, a6 from a cell")
    a("| to hist; d1 men left, d2 the move, d3 the step, d4 the same in a move, d5 the move to the square itself, d6 from a cell to")
    a("| the entry of hist.")
    a(".text", ".align 1", ".globl _gen_quiets_68k", "_gen_quiets_68k:")
    a("moveml #<a2,a3,a4,a5,a6,d2,d3,d4,d5,d6,d7>,-(a7)", "subql #8,a7")
    a("movl %d(a7),a4" % b, "lea %d(a4),a4" % S, "movl %d(a7),a1" % moves, "lea 1024(a1),a5", "movl %d(a7),a6" % hist, "subl a4,a6")
    a("moveq #0,d7", "lea %d(a4),a0" % (PIDX + 2 - S), "movl %d(a7),a3" % tried)
    for n in range(4):
        a("movl (a3)+,d0", "jeq Lgq_t%d" % n, "andw #127,d0", "addw d0,d0", "addw d0,d0", "movw 0(a0,d0.w),d0", "bset d0,d7", "Lgq_t%d:" % n)
    a("lea %d(a4),a2" % (PLIST - S), "movw %d(a4),d1" % (1040 + 2 - S), "movw %d(a4),d0" % (B_KING + 2 - S))
    a("tstb %d(a4)" % (B_SIDE + 3 - S), "jeq Lgq_w", "lea 64(a2),a2", "movw %d(a4),d1" % (1044 + 2 - S), "movw %d(a4),d0" % (B_KING + 6 - S))
    a("Lgq_w:", "addw d0,d0", "addw d0,d0", "movw 0(a0,d0.w),d0", "bset d0,d7")
    a("movl %d(a7),a3" % ci, "movl 8(a3),d2", "jeq Lgq_go", "lea 12(a3),a3", "subqw #1,d2")
    a("Lgq_pin:", "movl (a3)+,d0", "addw d0,d0", "addw d0,d0", "movw 0(a0,d0.w),d0", "bset d0,d7", "addw #16,d0", "bset d0,d7", "dbra d2,Lgq_pin")
    a("Lgq_go:", "moveq #0,d5", "subqw #1,d1")
    a("Lgq_man:", "movl (a2)+,d0", "movw d0,d5", "lslw #7,d5", "orw d0,d5", "addw d0,d0", "addw d0,d0", "lea 0(a4,d0.w),a3")
    a("movw (a3),d0", "moveq #0,d6", "movw d0,d6", "lslw #8,d6", "addw d6,d6", "addl a6,d6")
    a("lsrl #1,d7", "jcc Lgq_free", "bset #31,d7", "movl a1,%d(a7)" % SEG)
    a("Lgq_free:", "andw #7,d0", "subqw #1,d0", "jeq Lgq_pawn", "subqw #1,d0", "jeq Lgq_knight", "subqw #1,d0", "jeq Lgq_bishop",
      "subqw #1,d0", "jeq Lgq_rook", "subqw #2,d0", "jeq Lgq_king")

    def rays(steps, tag):
        for n, d in enumerate(steps):
            t = "Lgq_%s%d" % (tag, n)
            a("movl a3,a0", "movl d5,d2", "moveq #%d,d3" % (4 * d), "movw #%d,d4" % (d * 128), "jra %se" % t)
            a("%s:" % t, "movl d2,(a1)+", "movl 0(a0,d6),(a5)+", "%se:" % t, "addw d4,d2", "addw d3,a0", "tstw (a0)", "jeq " + t)

    def steps(offsets, tag):
        a("lea 0(a3,d6),a0")
        for n, d in enumerate(offsets):
            a("tstw %d(a3)" % (4 * d), "jne Lgq_%s%d" % (tag, n), "movw d5,d2", "addw #%d,d2" % (128 * d), "movl d2,(a1)+")
            a("movl %d(a0),(a5)+" % (4 * d), "Lgq_%s%d:" % (tag, n))

    def next_man():
        a("tstl d7", "jmi Lgq_seg", "dbra d1,Lgq_man", "jra Lgq_castle")

    rays(LINE + DIAG, "q")
    a("Lgq_next:")
    next_man()
    a("Lgq_rook:")
    rays(LINE, "r")
    next_man()
    a("Lgq_bishop:")
    rays((15, 17, -15, -17), "b")                   # movegen.c bishop_steps[]
    next_man()
    a("Lgq_knight:", "moveq #0,d2")
    steps(KNIGHT, "kn")
    next_man()
    a("Lgq_king:", "moveq #0,d0")
    for n, d in enumerate(LINE + DIAG):
        a("tstw %d(a3)" % (4 * d), "jne Lgq_kf%d" % n, "orb #%d,d0" % (1 << n), "Lgq_kf%d:" % n)
    a("tstb d0", "jeq Lgq_kx", "jbsr _king_steps_68k_r", "lea 0(a3,d6),a0", "moveq #0,d2")
    for n, d in enumerate(LINE + DIAG):
        a("lsrb #1,d0", "jcc Lgq_ki%d" % n, "movw d5,d2", "addw #%d,d2" % (128 * d), "movl d2,(a1)+", "movl %d(a0),(a5)+" % (4 * d), "Lgq_ki%d:" % n)
    a("Lgq_kx:")
    next_man()
    a("Lgq_pawn:", "lea 0(a3,d6),a0", "movl d5,d2", "tstb %d(a4)" % (B_SIDE + 3 - S), "jne Lgq_black")
    for who, up in (("white", 1), ("black", -1)):
        if up < 0:
            a("Lgq_black:")
        a("moveq #127,d0", "andw d5,d0", "cmpw #%d,d0" % (0x60 if up > 0 else 0x20), "%s Lgq_promo" % ("jcc" if up > 0 else "jcs"))
        a("tstw %d(a3)" % (64 * up), "jne Lgq_next", "addw #%d,d2" % (2048 * up), "movl d2,(a1)+", "movl %d(a0),(a5)+" % (64 * up))
        a("cmpw #%d,d0" % (0x20 if up > 0 else 0x60), "%s Lgq_next" % ("jcc" if up > 0 else "jcs"), "tstw %d(a3)" % (128 * up), "jne Lgq_next")
        a("addl #%d,d2" % ((8 << 17) + 2048 * up), "movl d2,(a1)+", "movl %d(a0),(a5)+" % (128 * up), "jra Lgq_next")
    a("Lgq_promo:", "moveq #-1,d0", "jra Lgq_out")
    a("Lgq_castle:", "moveq #3,d0", "moveq #6,d6", "tstb %d(a4)" % (B_SIDE + 3 - S), "jeq Lgq_cw", "moveq #12,d0", "moveq #14,d6")
    a("Lgq_cw:", "andw %d(a4),d0" % (CASTLE + 2 - S), "jeq Lgq_end")
    a("lslw #8,d6", "addw d6,d6", "addl a6,d6", "movl a1,%d(a7)" % SEG, "movl a1,-(a7)", "movl %d(a7),-(a7)" % (ci + 4), "movl %d(a7),-(a7)" % (b + 8))
    a("jbsr _gen_castling", "lea 12(a7),a7", "movl %d(a7),a1" % SEG, "addw d0,d0", "jeq Lgq_end", "addw d0,d0", "addw d0,a1", "moveq #-1,d7", "moveq #-1,d1")
    a("Lgq_seg:", "bclr #31,d7", "movl %d(a7),a0" % SEG, "movl a1,d2", "subl a0,d2", "jeq Lgq_sx", "lsrl #2,d2", "tstw d7", "jpl Lgq_look")
    a("movl d1,-(a7)", "movl a0,-(a7)", "movl d2,-(a7)", "movl a0,-(a7)", "movl %d(a7),-(a7)" % (ci + 16), "movl %d(a7),-(a7)" % (b + 20))
    a("jbsr _legal_filter_68k", "lea 20(a7),a7", "movl (a7)+,d1", "movl d0,d2")
    a("Lgq_look:", "movl %d(a7),a0" % SEG, "movl a0,a1", "lea 1024(a1),a5", "movl %d(a7),a3" % tried, "subqw #1,d2", "jcs Lgq_sx")
    a("Lgq_s:", "movl (a0)+,d0")
    a("cmpl (a3),d0", "jeq Lgq_sn", "cmpl 4(a3),d0", "jeq Lgq_sn", "cmpl 8(a3),d0", "jeq Lgq_sn", "cmpl 12(a3),d0", "jeq Lgq_sn")
    a("movl d0,(a1)+", "lsrw #5,d0", "andw #0x1fc,d0", "moveq #0,d3", "movw d0,d3", "addl d6,d3", "movl 0(a4,d3),(a5)+")
    a("Lgq_sn:", "dbra d2,Lgq_s")
    a("Lgq_sx:", "tstw d1", "jmi Lgq_end", "jeq Lgq_castle", "subqw #1,d1", "jra Lgq_man")
    a("Lgq_end:", "movl a1,d0", "subl %d(a7),d0" % moves, "asrl #2,d0")
    a("Lgq_out:", "addql #8,a7", "moveml (a7)+,#<a2,a3,a4,a5,a6,d2,d3,d4,d5,d6,d7>", "rts")
    return "\n".join(L) + "\n"


def genevasions():
    """gen_evasions_68k(): the legal moves out of check."""
    L = []

    def a(*lines):
        for x in lines:
            L.append(x if x.endswith(":") or x.startswith("|") else "\t" + x)

    S = B_SQ + 2                                    # a4: the low word of the cell of a1
    PLIST, PIDX = 912, 1048
    # on the stack: the squares that end the check, negated, the checker first; how many - 1; the moves of a man out of order
    AIMS, LAST_AIM, FIRST, SWAP = 0, 16, 18, 22
    LOCAL = SWAP + 32
    b, ci, moves = (LOCAL + 44 + 4 + 4 * n for n in range(3))
    a(HEAD)
    a("| gen_evasions_68k(b, ci, moves): movegen.c gen_legal_ci() for a side in check, the same list; -1, and the list is the")
    a("| work of the C, with an en passant square or a pawn before its promotion. In single check a man other than the king has to")
    a("| go to the checker or between it and the king, and a pinned man never can: its line meets the other one in the king.")
    a("| So no list of all moves is made. One table (givescheck.s) says by the difference of two squares which kinds of men get")
    a("| from one to the other on an empty board, and each man is asked for the few squares that matter.")
    a("| a1 moves out, a2 the men, a3 the squares wanted, a4 the cell of a1, a5 the table from the square of the man, a6 the table;")
    a("| d1 men left, d4 squares left, d5 the square of the man, d6 its code, d7 a bit for each man that is the king or pinned.")
    a(".text", ".align 1", ".globl _gen_evasions_68k", "_gen_evasions_68k:")
    a("movl 4(a7),a0", "cmpw #127,%d(a0)" % (B_EP + 2), "jeq Lgv_go", "moveq #-1,d0", "rts")
    a("Lgv_go:", "moveml #<a2,a3,a4,a5,a6,d2,d3,d4,d5,d6,d7>,-(a7)", "lea %d(a7),a7" % -LOCAL)
    a("lea %d(a0),a4" % S, "movl %d(a7),a1" % moves, "movl %d(a7),a3" % ci, "moveq #0,d7", "lea %d(a4),a0" % (PIDX + 2 - S))
    a("lea %d(a4),a2" % (PLIST - S), "movw %d(a4),d1" % (B_PCOUNT + 2 - S), "movl %d(a4),d3" % (B_KING - S), "lea _reach+119,a6")
    a("tstb %d(a4)" % (B_SIDE + 3 - S), "jeq Lgv_w", "lea 64(a2),a2", "movw %d(a4),d1" % (B_PCOUNT + 6 - S), "movl %d(a4),d3" % (B_KING + 4 - S))
    a("Lgv_w:", "subqw #1,d1", "movl d3,d0", "addw d0,d0", "addw d0,d0", "movw 0(a0,d0.w),d0", "bset d0,d7")
    a("movl 8(a3),d2", "jeq Lgv_np", "lea 12(a3),a5", "subqw #1,d2")
    a("Lgv_pin:", "movl (a5)+,d0", "addw d0,d0", "addw d0,d0", "movw 0(a0,d0.w),d0", "bset d0,d7", "dbra d2,Lgv_pin")
    a("Lgv_np:", "moveq #1,d0", "cmpl (a3),d0", "jeq Lgv_one", "moveq #-1,d7", "jra Lgv_men")     # two checkers: the king alone
    a("Lgv_one:", "movl 4(a3),d2", "lea %d(a7),a3" % AIMS, "movw d2,d0", "negw d0", "movw d0,(a3)+", "moveq #0,d4")
    a("lea _dir_between+119,a0", "subl d3,a0", "movb 0(a0,d2),d0", "jeq Lgv_aims", "extw d0")
    a("Lgv_l:", "addw d0,d3", "cmpw d2,d3", "jeq Lgv_aims", "movw d3,(a3)", "negw (a3)+", "addqw #1,d4", "jra Lgv_l")
    a("Lgv_aims:", "movw d4,%d(a7)" % LAST_AIM)
    a("Lgv_men:", "moveq #0,d5")
    a("Lgv_man:", "movl (a2)+,d5", "movw d5,d0", "addw d0,d0", "addw d0,d0", "movw 0(a4,d0.w),d6", "lsrw #1,d7", "jcs Lgv_king")
    a("moveq #7,d0", "andw d6,d0", "subqw #1,d0", "jeq Lgv_pawn")
    a("movl a6,a5", "addl d5,a5", "lea %d(a7),a3" % AIMS, "movw %d(a7),d4" % LAST_AIM, "movl a1,%d(a7)" % FIRST)
    a("Lgv_a:", "movw (a3)+,d0", "btst d6,0(a5,d0.w)", "dbne d4,Lgv_a", "jne Lgv_hit")
    a("Lgv_n:", "dbra d1,Lgv_man")
    a("Lgv_end:", "movl a1,d0", "subl %d(a7),d0" % moves, "asrl #2,d0")
    a("Lgv_out:", "lea %d(a7),a7" % LOCAL, "moveml (a7)+,#<a2,a3,a4,a5,a6,d2,d3,d4,d5,d6,d7>", "rts")

    a("Lgv_hit:", "movw d0,d2", "negw d2", "moveq #7,d3", "andw d6,d3", "subqw #2,d3", "jeq Lgv_yes")    # a knight is there at once
    a("movw d2,d3", "subw d5,d3", "lea _dir_between+119,a0", "movb 0(a0,d3.w),d3", "extw d3", "addw d3,d3", "addw d3,d3")
    a("movw d5,d0", "addw d0,d0", "addw d0,d0", "lea 0(a4,d0.w),a0", "movw d2,d0", "addw d0,d0", "addw d0,d0", "extl d0", "addl a4,d0")
    a("Lgv_ray:", "addw d3,a0", "cmpl a0,d0", "jeq Lgv_yes", "tstw (a0)", "jeq Lgv_ray", "jra Lgv_a1")
    a("Lgv_yes:", "extl d2", "lslw #7,d2", "orw d5,d2", "cmpw %d(a7),d4" % LAST_AIM, "jne Lgv_put", "bset #17,d2")
    a("Lgv_put:", "movl d2,(a1)+")
    a("Lgv_a1:", "dbra d4,Lgv_c", "jra Lgv_o")
    a("Lgv_c:", "movw (a3)+,d0", "btst d6,0(a5,d0.w)", "dbne d4,Lgv_c", "jne Lgv_hit", "Lgv_o:")
    a("movl a1,d2", "subl %d(a7),d2" % FIRST, "subql #8,d2", "jlt Lgv_n")
    # two moves or more of one man: in the order of the directions, as the generator goes round
    a("lsrw #2,d2", "addqw #1,d2", "movl %d(a7),a0" % FIRST, "lea %d(a7),a3" % SWAP, "movw d2,d0")
    a("Lgv_o1:", "movl (a0)+,(a3)+", "dbra d0,Lgv_o1", "movl %d(a7),a1" % FIRST)
    a("moveq #7,d0", "andw d6,d0", "subqw #2,d0", "lslw #3,d0", "lea Lgv_steps,a5", "addw d0,a5", "moveq #7,d4")
    a("Lgv_o2:", "movb (a5)+,d3", "jeq Lgv_o5", "lea %d(a7),a3" % SWAP, "movw d2,-(a7)")
    a("Lgv_o3:", "movl (a3)+,d0", "lsrw #7,d0", "andw #127,d0", "subw d5,d0", "lea _dir_between+119,a0", "movb 0(a0,d0.w),d6", "jne Lgv_o6", "movb d0,d6")
    a("Lgv_o6:", "cmpb d3,d6", "jne Lgv_o4", "movl -4(a3),(a1)+")
    a("Lgv_o4:", "dbra d2,Lgv_o3", "movw (a7)+,d2")
    a("Lgv_o5:", "dbra d4,Lgv_o2", "jra Lgv_n")

    # a pawn: one step, two, then the captures; the squares between are empty, the first one wanted is the checker's
    a("Lgv_pawn:", "tstb %d(a4)" % (B_SIDE + 3 - S), "jne Lgv_black")
    for who, up in (("w", 1), ("b", -1)):
        if up < 0:
            a("Lgv_black:")
        a("cmpw #%d,d5" % (0x60 if up > 0 else 0x20), "%s Lgv_promo" % ("jcc" if up > 0 else "jcs"))
        a("movw %d(a7),d4" % LAST_AIM, "jeq Lgv_%stake" % who, "subqw #1,d4", "lea %d(a7),a3" % (AIMS + 2), "moveq #0,d3")
        a("Lgv_%s1:" % who, "movw (a3)+,d0", "addw d5,d0", "addw #%d,d0" % (16 * up), "jeq Lgv_%ssingle" % who, "addw #%d,d0" % (16 * up), "jeq Lgv_%sdouble" % who)
        a("Lgv_%s2:" % who, "dbra d4,Lgv_%s1" % who)
        a("btst #0,d3", "jeq Lgv_%s3" % who, "movw d5,d0", "addw #%d,d0" % (16 * up), "extl d0", "lslw #7,d0", "orw d5,d0", "movl d0,(a1)+")
        a("Lgv_%s3:" % who, "btst #1,d3", "jeq Lgv_%stake" % who, "cmpw #%d,d5" % (0x20 if up > 0 else 0x60), "%s Lgv_%stake" % ("jcc" if up > 0 else "jcs", who))
        a("movw d5,d0", "addw d0,d0", "addw d0,d0", "lea %d(a4),a0" % (64 * up), "tstw 0(a0,d0.w)", "jne Lgv_%stake" % who)
        a("movw d5,d0", "addw #%d,d0" % (32 * up), "extl d0", "lslw #7,d0", "orw d5,d0", "bset #20,d0", "movl d0,(a1)+")
        a("Lgv_%stake:" % who, "movw %d(a7),d0" % AIMS, "movw d0,d3", "negw d3", "addw d5,d0")
        a("cmpw #%d,d0" % (-15 * up), "jeq Lgv_cap", "cmpw #%d,d0" % (-17 * up), "jeq Lgv_cap", "jra Lgv_n")
        a("Lgv_%ssingle:" % who, "bset #0,d3", "jra Lgv_%s2" % who, "Lgv_%sdouble:" % who, "bset #1,d3", "jra Lgv_%s2" % who)
    a("Lgv_cap:", "extl d3", "lslw #7,d3", "orw d5,d3", "bset #17,d3", "movl d3,(a1)+", "jra Lgv_n")
    a("Lgv_promo:", "moveq #-1,d0", "jra Lgv_out")

    # the king: its steps, and legal_filter() for them. With two checkers the other men come here too
    a("Lgv_king:", "moveq #7,d0", "andw d6,d0", "subqw #6,d0", "jne Lgv_n")
    # d3 a bit for each step to an empty square or an enemy man, d4 for each man, in the order of LINE + DIAG
    a("movw d5,d0", "addw d0,d0", "addw d0,d0", "lea 0(a4,d0.w),a0", "moveq #0,d3", "moveq #0,d4")
    # the whole of d6: btst asks for bit 23 where a step leaves the board (OFF)
    a("movl #0x7e00,d6", "tstb %d(a4)" % (B_SIDE + 3 - S), "jeq Lgv_kw", "moveq #0x7e,d6", "Lgv_kw:")
    for n, d in enumerate(LINE + DIAG):
        a("movw %d(a0),d0" % (4 * d), "jeq Lgv_k%d" % n, "btst d0,d6", "jeq Lgv_x%d" % n, "orb #%d,d4" % (1 << n), "Lgv_k%d:" % n)
        a("orb #%d,d3" % (1 << n), "Lgv_x%d:" % n)
    a("movl d3,d0", "jeq Lgv_n", "jbsr _king_steps_68k_r")
    a("movw d5,d2", "lslw #7,d2", "orw d5,d2")
    for n, d in enumerate(LINE + DIAG):
        a("lsrb #1,d0", "jcc Lgv_z%d" % n, "moveq #0,d3", "movw d2,d3", "addw #%d,d3" % (128 * d))
        a("btst #%d,d4" % n, "jeq Lgv_y%d" % n, "bset #17,d3", "Lgv_y%d:" % n, "movl d3,(a1)+", "Lgv_z%d:" % n)
    a("jra Lgv_n")
    a("| the steps of knight, bishop, rook and queen in the order of movegen.c")
    a("Lgv_steps:")
    for st in (KNIGHT, (15, 17, -15, -17, 0, 0, 0, 0), tuple(LINE) + (0, 0, 0, 0), LINE + DIAG):
        a(".byte " + ",".join(str(x) for x in st))
    return "\n".join(L) + "\n" + kingsteps()


NEAR_MEN, NEAR_STEPS = 8, 2                         # so many enemy men, or so many steps asked for: one pass over the men


def kingsteps():
    """king_steps_68k_r: which of the king's steps lead to a square that is not attacked?"""
    L = []

    def a(*lines):
        for x in lines:
            L.append(x if x.endswith(":") or x.startswith("|") else "\t" + x)

    S = B_SQ + 2
    PLIST = 912
    keep = "#<a0,a1,a2,a3,a5,a6,d1,d2,d3,d4,d5,d6>"
    a("| king_steps_68k_r: d0 a bit for each step of the king of the side to move that is asked for, in the order of LINE + DIAG;")
    a("| back in d0 (a clean long word, with the flags) those to squares that no enemy man attacks, the king lifted from his own. a4 the low")
    a("| word of the cell of a1. Nothing else changes. The answer of movegen.c king_move_legal() for each of them.")
    a("| With few enemy men or several steps one pass over the men (near_king_attacked()): king_reach[] says which squares beside the king")
    a("| a man reaches on an empty board; from a line piece the way is walked. A square that is not asked for counts as attacked at once.")
    a("| a0 the enemy list, a1 king_reach + 119 - the king, a2 dir_between + 119 - the king, a3 on a line, a5 the rows, a6 the cell of the")
    a("| king; d0 the square of a man, d2 the men left, d3 four times his square, then his cell, d4 his squares, d5 those settled, d6 the king.")
    a(".align 1", ".globl _king_steps_68k_r", "_king_steps_68k_r:", "moveml %s,-(a7)" % keep)
    a("moveq #0,d5", "movb d0,d5", "notb d5", "moveq #0,d6")
    a("lea %d(a4),a0" % (PLIST + 64 - S), "movw %d(a4),d2" % (B_PCOUNT + 6 - S), "movw %d(a4),d6" % (B_KING + 2 - S))
    a("tstb %d(a4)" % (B_SIDE + 3 - S), "jeq Lks_w", "lea -64(a0),a0", "movw %d(a4),d2" % (B_PCOUNT + 2 - S), "movw %d(a4),d6" % (B_KING + 6 - S))
    a("Lks_w:", "movw d6,d1", "addw d1,d1", "addw d1,d1", "lea 0(a4,d1.w),a6", "movw (a6),-(a7)", "clrw (a6)", "subqw #1,d2")
    a("cmpw #%d,d2" % NEAR_MEN, "jcs Lks_pass")
    # many men: with one or two steps each square is asked for by itself. d0 less its lowest bits, one by one
    a("andw #255,d0")
    for _ in range(NEAR_STEPS - 1):
        a("movw d0,d1", "subqw #1,d1", "andw d1,d0", "jeq Lks_few")
    a("Lks_pass:", "lea _king_reach+119,a1", "subl d6,a1", "lea _dir_between+119,a2", "subl d6,a2", "lea Lks_rows,a5")
    a("Lks_m:", "movl (a0)+,d0", "movw d0,d3", "addw d3,d3", "addw d3,d3", "movw 0(a4,d3.w),d1", "addw d1,d1", "movw 0(a5,d1.w),d1", "jmi Lks_line")
    a("addw d0,d1", "orb 0(a1,d1.w),d5", "dbra d2,Lks_m")
    a("Lks_end:", "movw (a7)+,(a6)", "moveq #0,d0", "movb d5,d0", "notb d0", "moveml (a7)+,%s" % keep, "tstl d0", "rts")
    a("| a line piece: from each of its squares not yet settled back to the piece")
    a("Lks_line:", "andw #0x7fff,d1", "addw d0,d1", "movb 0(a1,d1.w),d4", "movb d5,d1", "notb d1", "andb d1,d4", "jeq Lks_n")
    a("extl d3", "addl a4,d3")
    for n, step in enumerate(LINE + DIAG):
        a("lsrb #1,d4", "jcc Lks_k%d" % n, "movb %d(a2,d0.w),d1" % -step, "extw d1", "addw d1,d1", "addw d1,d1", "lea %d(a6),a3" % (4 * step))
        a("Lks_v%d:" % n, "addw d1,a3", "tstw (a3)", "jeq Lks_v%d" % n, "cmpl d3,a3", "jne Lks_k%d" % n, "orb #%d,d5" % (1 << n), "Lks_k%d:" % n)
    a("Lks_n:", "dbra d2,Lks_m", "jra Lks_end")
    a("| one square at a time: d4 the steps left, a2 the steps")
    a("Lks_few:", "movb d5,d4", "notb d4", "moveq #1,d3", "lea Lks_steps,a2")
    a("Lks_f:", "movb (a2)+,d2", "lsrb #1,d4", "jcc Lks_fn", "extw d2", "addw d6,d2", "moveq #0,d0", "movw d2,d0", "moveq #1,d1", "tstb %d(a4)" % (B_SIDE + 3 - S), "jeq Lks_fw", "moveq #0,d1")
    a("Lks_fw:", "lea %d(a4),a1" % -S, "jbsr _attacked_68k_r", "tstl d0", "jeq Lks_fn", "orb d3,d5")
    a("Lks_fn:", "addb d3,d3", "tstb d4", "jne Lks_f", "jra Lks_end")
    a("| by piece code: the row of king_reach[], bit 15 for a line piece")
    rows = [0, 239] + [239 * k + (0x8000 if 3 <= k <= 5 else 0) for k in range(2, 7)] + [0]
    a("Lks_rows:", ".word " + ",".join(str(r) for r in rows), ".word " + ",".join(str(r) for r in [0, 0] + rows[2:]))
    a("Lks_steps:", ".byte " + ",".join(str(x) for x in LINE + DIAG))
    return "\n".join(L) + "\n"


def threatens():
    """threatens_68k_r: does the man that has just moved attack a dearer man, or one that nobody defends? (see.c threatens())"""
    L = []

    def a(*lines):
        for x in lines:
            L.append(x if x.endswith(":") or x.startswith("|") else "\t" + x)

    a("| threatens_68k_r: see.c threatens() after a quiet move: d0 four times the square of the man that moved, the other side to move;")
    a("| 1 or 0 back in d0, with the flags. A knight, bishop, rook or queen of the other side that is dearer than the man settles it at")
    a("| once; the others wait on the stack, and only if there is no dearer one it is asked whether they are defended (attacked_68k_r), one")
    a("| by one. A line ends at its first man. a0 the cell of the man, a1 the one looked at, a2 the stack; d1 what stands there, d2 a bit for each")
    a("| code of the knights to queens of the other side, d3 for those that are dearer.")
    a(".align 1", ".globl _threatens_68k_r", "_threatens_68k_r:")
    a("movl a7,a2", "lea 2(a3,d0),a0", "movw (a0),d0", "moveq #0x3c,d2", "btst #3,d0", "jne Lth_b", "movl #0x3c00,d2", "Lth_b:")
    a("andw #7,d0", "subqw #1,d0", "jeq Lth_pawn", "movw #0x3030,d3", "andw d2,d3", "subqw #1,d0", "jeq Lth_knight", "subqw #1,d0", "jeq Lth_bishop")
    a("andw #0x2020,d3", "subqw #1,d0", "jeq Lth_rook", "moveq #0,d3", "subqw #1,d0", "jeq Lth_queen")

    def one(tag, off, after):
        """the man at the offset, whose code is in d1: one of those? dearer?"""
        a("Lth_%s:" % tag, "btst d1,d2", "jeq %s" % after, "pea %d(a0)" % off, "btst d1,d3", "jeq %s" % after, "jra Lth_yes")

    def steps(kind, squares):
        for n, d in enumerate(squares):
            a("Lth_%s%d:" % (kind, n), "movw %d(a0),d1" % (4 * d), "btst d1,d2", "jne Lth_%s%dh" % (kind, n))
        a("Lth_%s%d:" % (kind, len(squares)), "jra Lth_ask")
        for n, d in enumerate(squares):
            one("%s%dh" % (kind, n), 4 * d, "Lth_%s%d" % (kind, n + 1))

    def rays(kind, directions, last):
        for n, d in enumerate(directions):
            nxt = "Lth_%s%d" % (kind, n + 1)
            a("Lth_%s%d:" % (kind, n), "lea %d(a0),a1" % (4 * d), "movw (a1),d1", "jne Lth_%s%dm" % (kind, n), "Lth_%s%dl:" % (kind, n), "lea %d(a1),a1" % (4 * d), "movw (a1),d1", "jeq Lth_%s%dl" % (kind, n))
            a("Lth_%s%dm:" % (kind, n), "btst d1,d2", "jeq " + nxt, "movl a1,-(a7)", "btst d1,d3", "jeq " + nxt, "jra Lth_yes")
        a("Lth_%s%d:" % (kind, len(directions)), "jra " + last)

    a("Lth_king:", "lea Lth_ksteps,a1", "moveq #7,d3")     # rare: nothing is dearer than a king
    a("Lth_k1:", "movw (a1)+,d0", "movw 0(a0,d0.w),d1", "btst d1,d2", "jeq Lth_k2", "pea 0(a0,d0.w)", "Lth_k2:", "dbra d3,Lth_k1", "jra Lth_ask")
    a("Lth_knight:")
    steps("n", KNIGHT)
    a("Lth_pawn:", "tstb d2", "jne Lth_pb")         # every one of them is dearer than a pawn
    for tag, up in (("w", 1), ("b", -1)):
        if up < 0:
            a("Lth_pb:")
        a("movw %d(a0),d1" % (60 * up), "btst d1,d2", "jne Lth_yes", "movw %d(a0),d1" % (68 * up), "btst d1,d2", "jne Lth_yes", "moveq #0,d0", "rts")
    a("Lth_queen:", "moveq #1,d0")                  # the diagonals, then the lines
    a("Lth_bishop:")
    rays("d", DIAG, "Lth_diag")
    a("Lth_diag:", "tstw d0", "jeq Lth_ask")
    a("Lth_rook:")
    rays("r", LINE, "Lth_ask")
    a("Lth_yes:", "movl a2,a7", "moveq #1,d0", "rts")
    a("Lth_ask:", "cmpl a2,a7", "jeq Lth_no")
    a("Lth_next:", "movl (a7)+,d0", "subl a3,d0", "lsrl #2,d0", "movl %d(a4),d1" % B_SIDE, "movl a4,a1", "jbsr _attacked_68k_r", "tstl d0", "jeq Lth_yes", "cmpl a2,a7", "jne Lth_next")
    a("Lth_no:", "moveq #0,d0", "rts")
    a("Lth_ksteps:", ".word " + ",".join(str(4 * d) for d in LINE + DIAG))
    return "\n".join(L) + "\n"


TT12 = False                    # as in native000.py


def searchnode():
    """search_68k() and the recursion behind it."""
    NEXT, BOUND, age = (12, 4, "d4") if TT12 else (16, 13, "14(a0)")        # a bucket's second entry; the byte that is 0 in an empty one; its age
    # a0 the bucket of the position, 32 bytes or 24 of them
    bucket = ["andl _tt_mask,d0", "lsll #%d,d0" % (3 if TT12 else 5), "movl _tt_table,a0", "addl d0,a0"] + ["addl d0,d0", "addl d0,a0"] * TT12
    known = ["movl #0x1fffff,d0", "andl 4(a0),d0", "movl d0,%d(a7)" % TT0] if TT12 else ["movl 4(a0),%d(a7)" % TT0]
    L = []

    def a(*lines):
        for x in lines:
            L.append(x if x.endswith(":") or x.startswith("|") else "\t" + x)

    def call(name, *args):
        """A routine by the C convention; an argument is ("lea", frame offset), ("l", the same: a long word there),
        ("w", the same: a word there that is not negative) or an operand to push. The result is in d0."""
        n = 0
        for x in reversed(args):
            if isinstance(x, tuple):
                k, off = x
                if k == "w":
                    a("moveq #0,d0", "movw %d(a7),d0" % (off + n), "movl d0,-(a7)")
                else:
                    a("%s %d(a7)%s" % ("pea" if k == "lea" else "movl", off + n, "" if k == "lea" else ",-(a7)"))
            else:
                a("movl %s,-(a7)" % x)
            n += 4
        a("jbsr " + name)
        a("addql #%d,a7" % n if n <= 8 else "lea %d(a7),a7" % n)

    def new_list(at=MOVES):
        """d0 moves at the frame's offset at, their scores 1,024 bytes behind; or, with at = 0, where a5 stands"""
        a("movw d0,%d(a7)" % LEFT, "subqw #1,d0", "movw d0,%d(a7)" % SCAN)
        if at:
            a("lea %d(a7),a5" % at)

    def stage(label):
        """where the node goes on after the next move"""
        a("movl #%s,%d(a7)" % (label, CONT))

    def tried():
        """the quiet move in d0 is one that a cut-off by a later move will mark down"""
        a("movl %d(a7),a0" % TRIEDP, "movl d0,(a0)+", "movl a0,%d(a7)" % TRIEDP)

    def tried_if_quiet(tag):
        a("movl d0,d1", "andl #0x3c000,d1", "jne Lse_%s" % tag)
        tried()
        a("Lse_%s:" % tag)

    def threats(tag):
        """static_threats(), once a node"""
        a("tstl %d(a7)" % TH_KNOWN, "jne Lse_%s" % tag)
        call("_pieces_en_prise_68k", "a4", "%d(a4)" % B_SIDE, ("lea", TH + 4))
        a("movl d0,%d(a7)" % TH, "addql #1,%d(a7)" % TH_KNOWN, "Lse_%s:" % tag)

    def squares():
        """of the move: d1 from, d2 to"""
        a("movl %d(a6),d0" % PD_MOVE, "moveq #127,d1", "andw d0,d1", "moveq #0,d2", "movw d0,d2", "andw #0x3f80,d2", "lsrw #7,d2")

    def answers(tag, yes):
        """answers_threat() for the squares d1 and d2"""
        a("lea %d(a7),a1" % TH, "movl (a1)+,d0", "jeq Lse_%sn" % tag, "subqw #1,d0")
        a("Lse_%st:" % tag, "cmpl (a1)+,d1", "dbeq d0,Lse_%st" % tag, "jeq " + yes)
        a("Lse_%sn:" % tag, "movl %d(a7),d0" % TH_NULL, "jeq Lse_%sx" % tag)
        a("moveq #127,d3", "andw d0,d3", "lsrl #7,d0", "andl #127,d0", "cmpw d0,d1", "jeq " + yes, "cmpw d3,d2", "jeq " + yes)
        a("lea _dir_between+119,a1", "subl d3,a1", "movb 0(a1,d0),d3", "jeq Lse_%sx" % tag, "cmpb 0(a1,d2),d3", "jne Lse_%sx" % tag)
        a("lea _dir_between+119,a1", "addl d0,a1", "subl d2,a1", "cmpb (a1),d3", "jeq " + yes, "Lse_%sx:" % tag)

    def push(tag, yes):
        """advanced_pawn_push() for the squares d1 and d2; leaves the piece in d3"""
        a("movw d1,d3", "addw d3,d3", "addw d3,d3", "movw 2(a3,d3.w),d3", "moveq #7,d0", "andw d3,d0", "subqw #1,d0", "jne Lse_%sx" % tag)
        a("tstb %d(a4)" % (B_SIDE + 3), "jne Lse_%sb" % tag, "cmpw #0x50,d2", "jcc " + yes, "jra Lse_%sx" % tag)
        a("Lse_%sb:" % tag, "cmpw #0x30,d2", "jcs " + yes, "Lse_%sx:" % tag)

    a(HEAD)
    a("| search_68k(alpha, beta, depth, ply, verify, check): search.c search() below the root, the same tree. m68k/gen/search000.py")
    a("| says what a node with the window alpha, alpha + 1 leaves out; Lsp is the entry of the others, with beta in a0.")
    a("| a3 squares, a4 the board, a5 the list the moves come from, a6 the entry of this ply in pd[], whose move is the one being")
    a("| tried; d4 alpha, d5 the evaluation, then the best value, d6 depth, d7 ply. Lse, the entry of the recursion: d0 alpha,")
    a("| d1 depth (1 or more), d2 check, d3 256 if a pass is allowed + verify; a6 and d7 those of the parent; the value in d0.")
    a(".text", ".align 1", ".globl _search_68k", "_search_68k:")
    a("moveml #<a2,a3,a4,a5,a6,d2,d3,d4,d5,d6,d7>,-(a7)")
    a("movl _qs_env,a0", "movl (a0),a4", "lea %d(a4),a3" % B_SQ)
    a("movl 60(a7),d7", "subql #1,d7", "movl d7,d0", "lsll #4,d0", "lea _pd,a6", "addl d0,a6")
    a("movl #256,d3", "orw 66(a7),d3", "movl 48(a7),d0", "movl 52(a7),a0", "movl 56(a7),d1", "movl 68(a7),d2")
    a("movl a0,d4", "subl d0,d4", "subql #1,d4", "jne Lse_c1", "jbsr Lse_ask", "jra Lse_c2", "Lse_c1:", "jbsr Lsp")
    a("Lse_c2:", "moveml (a7)+,#<a2,a3,a4,a5,a6,d2,d3,d4,d5,d6,d7>", "rts")
    a("| where a search may follow one that was stopped: the node counts, no more")
    a("Lse_askq:", "tstl _stop", "jeq _qsearch_tt_68k_r", "jra Lse_as0")
    a("Lse_ask:", "tstl _stop", "jeq Lse", "Lse_as0:", "addqb #8,_node_tick", "jcc Lse_as1", "addl #32,_nodes+4", "jcc Lse_as1", "addql #1,_nodes", "Lse_as1:", "moveq #0,d0", "rts")

    # ---- what is rare at the head of a node
    a("| node_tick counts the nodes by eights: its carry is the 32nd, where the long words take them and the clock is asked (search.c)")
    a("Lse_poll:", "addl #32,_nodes+4", "jcc Lse_nc", "addql #1,_nodes", "Lse_nc:", "movl _qs_env+48,a0", "jsr (a0)", "tstl _stop", "jeq Lse_np", "jra Lse_ret0")
    a("Lse_still:", "cmpw #100,d0", "jcc Lse_ret0")   # is_repetition(): every second position back to the last capture or pawn move
    a("movw %d(a4),d1" % (B_PLY + 2), "cmpw d1,d0", "jls Lse_st1", "movw d1,d0")
    a("Lse_st1:", "subqw #4,d0", "jcs Lse_nr", "lsrw #1,d0")
    a("movl a4,a0", "addl %d(a4),a0" % B_COUNT, "lea %d(a0),a0" % (24 - 4 * UNDO))
    a("movl %d(a4),d1" % B_KEY_LO, "movl %d(a4),d2" % B_KEY_HI)
    a("Lse_st2:", "cmpl (a0),d1", "jeq Lse_st4", "Lse_st3:", "lea %d(a0),a0" % (-2 * UNDO), "dbra d0,Lse_st2", "jra Lse_nr")
    a("Lse_st4:", "cmpl 4(a0),d2", "jne Lse_st3", "jra Lse_ret0")
    a("Lse_few:", "tstb %d(a4)" % (B_COUNT + 7), "jne Lse_mat", "tstb %d(a4)" % (B_COUNT + 39), "jne Lse_mat")
    # insufficient_material(): a rook or a queen is enough; without them three men are a draw, and of four the C knows the bishops
    a("movb %d(a4),d0" % (B_COUNT + 19), "orb %d(a4),d0" % (B_COUNT + 51), "orb %d(a4),d0" % (B_COUNT + 23), "orb %d(a4),d0" % (B_COUNT + 55), "jne Lse_mat")
    a("movw %d(a4),d0" % (B_PCOUNT + 2), "addw %d(a4),d0" % (B_PCOUNT + 6), "subqw #4,d0", "jne Lse_ret0")
    call("_insufficient_material", "a4")
    a("tstl d0", "jeq Lse_mat", "jra Lse_ret0")
    a("Lse_mate:")                                  # mate distance pruning
    a("movl #%d,d0" % -MATE, "addl d7,d0", "cmpl d0,d4", "jlt Lse_ret", "movl #%d,d0" % (MATE - 1), "subl d7,d0", "cmpl d0,d4", "jlt Lse_nm")
    a("movl d4,d0", "jra Lse_ret")
    a("Lse_leaf:", "jbsr _net_eval_68k_r", "jra Lse_ret")
    a("Lse_ck:")                                    # in check: one ply more
    a("movl _root_depth,d0", "addl d0,d0", "addql #8,d0", "cmpl d0,d7", "jge Lse_probe", "addql #1,d6", "movw #1,%d(a7)" % EXT, "jra Lse_probe")

    # ---- the node
    a("Lse:", "moveml #<a5,a6,d4,d5,d6,d7>,-(a7)", "lea %d(a7),a7" % -FRAME)
    a("lea 16(a6),a6", "addql #1,d7", "movl d0,d4", "movl d1,d6")
    a("movw d2,%d(a7)" % INCHECK, "movw d3,%d(a7)" % FLAGS, "orw #256,d3", "movw d3,%d(a7)" % CHILD, "clrl %d(a7)" % EXT, "clrw %d(a7)" % OPEN)
    a("addqb #8,_node_tick", "jcs Lse_poll")
    a("Lse_np:", "cmpl _search_stack_floor,a7", "jcs Lse_leaf")
    a("movw %d(a4),d0" % (B_FIFTY + 2), "cmpw #4,d0", "jcc Lse_still")
    a("Lse_nr:", "movw %d(a4),d0" % (B_PCOUNT + 2), "addw %d(a4),d0" % (B_PCOUNT + 6), "subqw #4,d0", "jle Lse_few")
    a("Lse_mat:", "movw d4,d0", "addw #%d,d0" % MB, "cmpw #%d,d0" % (2 * MB), "jhi Lse_mate")
    a("Lse_nm:", "cmpw #%d,d7" % (MAX_PLY - 4), "jge Lse_leaf")
    a("lea %d(a7),a0" % TRIED, "movl a0,%d(a7)" % TRIEDP, "clrl %d(a7)" % TH_NULL, "clrl %d(a7)" % TH_KNOWN)
    a("tstw %d(a7)" % INCHECK, "jne Lse_ck")
    a("Lse_probe:")                                 # tt_probe()
    a("movl %d(a4),d0" % B_KEY_LO, *bucket, "movl a0,%d(a7)" % SLOT)
    a("movl %d(a4),d0" % B_KEY_HI, "cmpl (a0),d0", "jeq Lse_p0")
    a("Lse_p1:", "lea %d(a0),a0" % NEXT, "cmpl (a0),d0", "jne Lse_miss", "tstb %d(a0)" % BOUND, "jne Lse_hit")
    a("Lse_miss:", "clrl %d(a7)" % TT0, "tstw %d(a7)" % INCHECK, "jne Lse_nostat")
    a("jbsr _net_eval_68k_r", "movl d0,d5", "movw d0,%d(a7)" % STATIC, "jra Lse_eval")
    a("Lse_p0:", "tstb %d(a0)" % BOUND, "jeq Lse_p1")
    a("Lse_hit:", *known, "movw 8(a0),d0")
    a("cmpw #%d,d0" % MB, "jlt Lse_h1", "subw d7,d0", "jra Lse_h2")
    a("Lse_h1:", "cmpw #%d,d0" % -MB, "jgt Lse_h2", "addw d7,d0")
    a("Lse_h2:", *(("moveq #0,d2", "movb 4(a0),d2", "moveq #3,d1", "andb d2,d1", "lsrw #2,d2") if TT12 else ("movb 13(a0),d1", "moveq #0,d2", "movb 12(a0),d2")))
    a("cmpw d6,d2", "jlt Lse_shal")
    a("cmpb #2,d1", "jgt Lse_tcut", "jeq Lse_tlow", "cmpw d4,d0", "jgt Lse_shal")
    a("Lse_tcut:", "movl %d(a7),%d(a6)" % (TT0, PD_BEST), "extl d0", "jra Lse_ret")
    a("Lse_tlow:", "cmpw d4,d0", "jgt Lse_tcut")
    a("Lse_shal:", "tstw %d(a7)" % INCHECK, "jne Lse_nostat")
    a("movw 10(a0),d5", "extl d5", "movw d5,%d(a7)" % STATIC)
    a("subqb #2,d1", "jgt Lse_eval", "jeq Lse_elow")   # TTEval: a bound on the right side of the evaluation
    a("cmpw d5,d0", "jge Lse_eval", "cmpw #%d,d0" % -MB, "jle Lse_eval", "movw d0,d5", "extl d5", "jra Lse_eval")
    a("Lse_elow:", "cmpw d5,d0", "jle Lse_eval", "cmpw #%d,d0" % MB, "jge Lse_eval", "movw d0,d5", "extl d5")
    a("Lse_eval:", "movw d5,%d(a7)" % EVAL, "cmpw d4,d5", "jle Lse_low")

    # ---- the evaluation reaches beta: reverse futility
    a("cmpw #%d,d6" % TUNED["RFPD"], "jgt Lse_null")
    a("movw d6,d1", "addw d1,d1", "lea Lse_rfp,a0", "movw d5,d0", "subw 0(a0,d1.w),d0", "cmpw d4,d0", "jle Lse_null")
    a("cmpw #%d,d4" % -MB, "jlt Lse_null", "cmpw #%d,d4" % (MB - 1), "jge Lse_null")
    if TUNED["RFW"]:                                # d4 is beta - 1
        a("movw d0,d1", "extl d1", "subl d4,d1", "cmpl #%d,d1" % TUNED["RFW"], "jle Lse_rfa", "movl d5,d0", "jra Lse_ret", "Lse_rfa:")
    if TUNED["RFPE"] > 1:                           # the men in danger are asked for from this depth on
        a("cmpw #%d,d6" % TUNED["RFPE"], "jlt Lse_rfe")
    if TUNED["RFPE"]:
        a("movw d0,%d(a7)" % RED)
        call("_best_en_prise_68k", "a4", "%d(a4)" % B_SIDE)
        a("movw %d(a7),d1" % RED, "subw d0,d1", "cmpw d4,d1", "jle Lse_null", "negl d0", "addl d5,d0", "jra Lse_ret")
    if TUNED["RFPE"] != 1:                          # or never: the evaluation is the value of the node
        a("Lse_rfe:", "movl d5,d0", "jra Lse_ret")
    # ---- the null move
    a("Lse_null:", "cmpw #%d,d6" % TUNED["NULLD"], "jlt Lse_picker", "tstb %d(a7)" % FLAGS, "jeq Lse_picker")
    a("lea %d(a4),a0" % (B_COUNT + 2 * 4 + 2), "tstb %d(a4)" % (B_SIDE + 3), "jeq Lse_nw", "lea 32(a0),a0")
    a("Lse_nw:", "movw (a0),d0", "orw 4(a0),d0", "orw 8(a0),d0", "orw 12(a0),d0", "jeq Lse_picker")
    a("movl d6,d1", "lsrl #2,d1", "negl d1", "addl d6,d1", "subql #%d,d1" % (1 + TUNED["NULLR"]))
    a("movw d5,d0", "subw d4,d0", "cmpw #%d,d0" % TUNED["NULLE"], "jle Lse_n1", "subql #1,d1", "cmpw #%d,d0" % (2 * TUNED["NULLE"]), "jle Lse_n1", "subql #1,d1")
    a("Lse_n1:", "movl a4,a0", "addl %d(a4),a0" % B_COUNT, "clrl (a0)+", "clrl (a0)+", "addql #4,a0")   # make_null()
    a("lea %d(a4),a1" % B_CASTLE, "movl (a1)+,(a0)+", "movl (a1)+,d2", "movl d2,(a0)+", "movl (a1),(a0)+", "clrl (a1)+")
    a("movl (a1)+,d0", "movl d0,(a0)+", "movl (a1),d3", "movl d3,(a0)")
    a("cmpw #127,d2", "jne Lse_nep")
    a("Lse_n2:", "movl _z_side_hi,d2", "eorl d2,d3", "movl d3,(a1)", "movl _z_side_lo,d3", "eorl d3,d0", "movl d0,-(a1)")
    a("bchg #0,%d(a4)" % (B_SIDE + 3), "addql #1,%d(a4)" % B_PLY, "addl #%d,%d(a4)" % (UNDO, B_COUNT))
    a("clrl %d(a6)" % PD_MOVE, "clrl %d(a6)" % (16 + PD_BEST))
    a("movl d4,d0", "notl d0", "tstl d1", "jle Lse_nq", "moveq #0,d2", "moveq #0,d3", "movb %d(a7),d3" % (FLAGS + 1), "jbsr Lse")
    a("Lse_n3:", "bchg #0,%d(a4)" % (B_SIDE + 3), "subql #1,%d(a4)" % B_PLY, "subl #%d,%d(a4)" % (UNDO, B_COUNT))
    a("movl a4,a0", "addl %d(a4),a0" % B_COUNT, "lea 16(a0),a0", "lea %d(a4),a1" % B_EP)
    a("movl (a0)+,(a1)+", "movl (a0)+,(a1)+", "movl (a0)+,(a1)+", "movl (a0)+,(a1)+")
    a("tstl _stop", "jne Lse_ret0", "negl d0", "cmpw d4,d0", "jle Lse_nfail")
    a("tstb %d(a7)" % (FLAGS + 1), "jne Lse_verify", "cmpw #%d,d0" % MB, "jlt Lse_ret", "movl d4,d0", "addql #1,d0", "jra Lse_ret")
    if TUNED["NVU"]:
        # T_NVU: more than 5 units, with 3 for a knight or a bishop, 5 for a rook and 9 for a queen, are a queen or any two of the others: the
        # board's counts by piece (UNDO_AT stands apart) say so without a look at the men
        assert TUNED["NVU"] == 5
        a("Lse_verify:", "cmpw #%d,d6" % TUNED["NVD"], "jge Lse_ver", "lea %d(a4),a0" % (B_COUNT + 2 * 4 + 2), "tstb %d(a4)" % (B_SIDE + 3), "jeq Lse_nv1", "lea 32(a0),a0")
        a("Lse_nv1:", "tstw 12(a0)", "jne Lse_nvc", "movw (a0),d1", "addw 4(a0),d1", "addw 8(a0),d1", "subqw #2,d1", "jlt Lse_ver")
        a("Lse_nvc:", "cmpw #%d,d0" % MB, "jlt Lse_ret", "movl d4,d0", "addql #1,d0", "jra Lse_ret")
        a("Lse_ver:")
    else:
        a("Lse_verify:")
    a("subql #1,d6", "movw #256,%d(a7)" % CHILD, "movw #1,%d(a7)" % FAILH, "jra Lse_picker")
    a("Lse_nfail:", "movl %d(a6),%d(a7)" % (16 + PD_BEST, TH_NULL), "cmpw #%d,d0" % -MB, "jgt Lse_picker")
    a("tstw %d(a7)" % EXT, "jne Lse_picker", "movl _root_depth,d0", "addl d0,d0", "addql #8,d0", "cmpl d0,d7", "jge Lse_picker")
    a("addql #1,d6", "movw #1,%d(a7)" % EXT, "jra Lse_picker")
    a("Lse_nq:", "movl d4,d1", "negl d1", "movl d7,a0", "addql #1,a0", "subl a1,a1", "jbsr _qsearch_tt_68k_r",
      "jra Lse_n3")
    a("Lse_nep:", "movl #127,%d(a4)" % B_EP, "andw #7,d2", "addw d2,d2", "addw d2,d2")
    a("lea _z_ep_lo,a0", "movl 0(a0,d2.w),a0", "exg d3,a0", "eorl d3,d0", "movl a0,d3", "lea _z_ep_hi,a0", "movl 0(a0,d2.w),d2", "eorl d2,d3", "jra Lse_n2")

    # ---- the evaluation is not above alpha: razoring
    a("Lse_low:", "cmpw #%d,d6" % TUNED["RAZD"], "jgt Lse_picker")
    a("movw d6,d1", "addw d1,d1", "lea Lse_raz,a0", "movw d5,d0", "addw 0(a0,d1.w),d0", "cmpw d4,d0", "jgt Lse_picker", "cmpw #%d,d4" % -MB, "jle Lse_picker")
    a("movl d4,d0", "movl d4,d1", "addql #1,d1", "movl d7,a0", "subl a1,a1", "jbsr _qsearch_tt_68k_r")
    a("tstl _stop", "jne Lse_ret0", "cmpw d4,d0", "jle Lse_ret", "jra Lse_picker")
    a("Lse_nostat:", "clrw %d(a7)" % STATIC)

    # ---- the moves
    a("Lse_picker:", "movw %d(a7),%d(a7)" % (OPEN, LEGAL), "movl #-32000,d5", "movl %d(a7),d0" % TT0, "movl d0,%d(a7)" % TTM)
    if BEFORE:                                      # ASKS: is Lse_before asked? Not with few men or with kings and pawns alone, which the network does not judge
        a("moveq #-5,d1", "addw %d(a4),d1" % (B_PCOUNT + 2), "addw %d(a4),d1" % (B_PCOUNT + 6), "tstw %d(a4)" % (B_PHASE + 2), "jne Lse_pi1", "moveq #0,d1", "Lse_pi1:", "movw d1,%d(a7)" % ASKS)
    a("movl %d(a6),d1" % (PD_MOVE - 16), "jeq Lse_nocm")   # the countermove, as it stands before the node's moves are searched
    a("andw #0x3f80,d1", "lsrw #5,d1", "movw 2(a3,d1.w),d2", "lsrw #2,d1", "andw #15,d2", "lslw #7,d2", "addw d1,d2", "addw d2,d2", "addw d2,d2")
    a("lea _countermove,a0", "movl 0(a0,d2.w),d1")
    a("Lse_nocm:", "movl d1,%d(a7)" % CM, "tstw %d(a7)" % INCHECK, "jne Lse_evade")
    a("tstl d0", "jeq Lse_caps")

    def playable(m, no):
        call("_pseudo_legal_68k", "a4", "#_no_check", (m if isinstance(m, tuple) else m))
        a("tstl d0", "jeq " + no)
        a("movl %d(a7),d0" % m[1], "jbsr _legal_not_in_check_68k_r", "tstl d0", "jeq " + no)

    playable(("l", TTM), "Lse_nott")
    stage("Lse_caps")
    a("movl %d(a7),d0" % TTM)
    tried_if_quiet("ttc")
    a("jra Lse_move")
    a("Lse_nott:", "clrl %d(a7)" % TTM)
    a("Lse_caps:")
    # The captures and queen promotions in the order of pick_captures(), taken from the generator's keys as the quiescence
    # takes them (qsearchtt.s): the exchange and the legality are asked for a move when its turn comes, and most nodes end
    # before the last. A losing one goes aside; so those come out best first, the order of best_bad_capture().
    # legal_not_in_check() is enough, for the side is in no check here: INCHECK is exact in every position that can come up, the
    # first being one of set_fen(), which refuses a board whose side not to move is in check (tests/m68k/integrity.c asks it).
    a("lea %d(a7),a0" % MOVES, "lea %d(a7),a1" % SCORES, "moveq #0x7e,d0", "jbsr _gen_captures_keys_68k_r")
    a("clrl %d(a7)" % NBAD, "clrl %d(a7)" % NUND)
    new_list(0)
    stage("Lse_cap")
    a("Lse_cap:", "subqw #1,%d(a7)" % LEFT, "jcs Lse_k1")
    a("lea %d(a7),a0" % SCORES, "movw %d(a7),d1" % SCAN, "movw (a0)+,d0", "movl a0,a1", "subqw #1,d1", "jcs Lse_ca3")
    a("Lse_ca1:", "cmpw (a0)+,d0", "dbgt d1,Lse_ca1", "jle Lse_ca3", "movw -2(a0),d0", "movl a0,a1", "dbra d1,Lse_ca1")
    a("Lse_ca3:", "movw #0x7fff,-(a1)", "movl a1,d1", "subl a7,d1", "addl d1,d1", "lea %d(a7),a0" % (MOVES - 2 * SCORES), "movl 0(a0,d1),a5")
    a("cmpl %d(a7),a5" % TTM, "jeq Lse_cap", "subw #17,d0", "jlt Lse_cprom")
    a("addw d0,d0", "addw d0,d0", "lea _qs_value,a0", "movl 0(a0,d0.w),d2", "movw d2,d3", "swap d2", "cmpw d2,d3", "jle Lse_cl")
    a("movl a5,d0", "moveq #0,d1", "movw d0,d1", "andw #0x3f80,d1", "lsrw #5,d1", "lea 2(a3,d1),a1")
    a("moveq #127,d1", "andw d0,d1", "addw d1,d1", "addw d1,d1", "lea 2(a3,d1),a2", "jbsr _see_go_68k_r")
    a("Lse_cs1:", "tstl d0", "jne Lse_cl")
    a("lea %d(a7),a0" % ASIDE, "movl %d(a7),d0" % NBAD, "movl a5,0(a0,d0)", "addql #4,%d(a7)" % NBAD, "jra Lse_cap")
    a("Lse_cl:", "movl a5,d0", "jbsr _legal_not_in_check_68k_r", "tstl d0", "jeq Lse_cap", "movl a5,d0", "jra Lse_move")
    a("Lse_cprom:", "addqw #%d,d0" % 8, "addqw #1,d0", "jeq Lse_cl")      # a promotion without capture: before those with one
    a("movw %d(a7),d1" % SCAN, "moveq #8,d2", "lea %d(a7),a0" % SCORES)
    a("Lse_cp1:", "cmpw (a0)+,d2", "dbeq d1,Lse_cp1", "jne Lse_cp2")
    a("addqw #8,d0", "movw d0,(a1)", "movl a0,a1", "moveq #8,d0", "jra Lse_ca3")
    a("Lse_cp2:", "movl a5,d0", "moveq #0,d1", "jbsr _see_ge_68k_r", "jra Lse_cs1")

    def killer(tag, source, slot, others, after):
        a("Lse_%s:" % tag, "movl %s,d0" % source, "jeq Lse_%sn" % tag, "movl d0,d1", "andl #0x3c000,d1", "jne Lse_%sn" % tag)
        for o in others:
            a("cmpl %d(a7),d0" % o, "jeq Lse_%sn" % tag)
        a("movl d0,%d(a7)" % slot)
        playable(("l", slot), "Lse_%sn" % tag)
        stage("Lse_" + after)
        a("movl %d(a7),d0" % slot)
        tried()
        a("jra Lse_move", "Lse_%sn:" % tag, "clrl %d(a7)" % slot)

    killer("k1", "(a6)", K1, [TTM], "k2")
    killer("k2", "4(a6)", K2, [TTM, K1], "k3")
    killer("k3", "%d(a7)" % CM, CM, [TTM, K1, K2], "quiets")

    # ---- the quiet moves; near the leaves futility may have settled that all but a few are dropped
    def pick_quiets():
        a("movl d0,d2")
        call("_pick_quiets_68k", "a4", ("lea", MOVES), ("lea", SCORES), "d2", ("lea", TTM), ("lea", ASIDE + 1020), ("lea", NUND), "#_history")
        new_list()

    a("Lse_quiets:")
    call("_check_info_68k", "a4", ("lea", CI))
    a("cmpw #2,d6", "jgt Lse_all", "tstw %d(a7)" % OPEN, "jne Lse_all", "movw %d(a7),d0" % EVAL)
    a("cmpw #1,d6", "jne Lse_q2", "addw #%d,d0" % TUNED["FUT1"], "jra Lse_q3", "Lse_q2:", "addw #%d,d0" % TUNED["FUT2"])
    a("Lse_q3:", "cmpw d4,d0", "jgt Lse_all", "cmpw #%d,d4" % -MB, "jle Lse_all")
    a("tstw %d(a7)" % LEGAL, "jeq Lse_one")
    call("_gen_undropped", "a4", ("lea", CI), ("lea", MOVES), ("lea", TH))
    pick_quiets()
    a("Lse_rest:")
    stage("Lse_kept")
    a("Lse_kept:", "subqw #1,%d(a7)" % LEFT, "jcs Lse_bad", "jbsr Lse_pick")
    tried()
    a("jra Lse_move")
    def all_quiets(tag):
        call("_gen_quiets_68k", "a4", ("lea", CI), ("lea", MOVES), ("lea", TTM), "#_history")
        a("tstl d0", "jmi Lse_%sr" % tag)
        new_list()
        a("Lse_%s:" % tag)
        rare.append(tag)

    rare = []

    a("Lse_one:")                                   # one legal move is searched first
    all_quiets("g1")
    stage("Lse_drop")
    a("subqw #1,%d(a7)" % LEFT, "jcs Lse_bad", "jbsr Lse_pick")
    tried()
    a("jra Lse_move")

    def prune(keep_pushes):
        """of a sorted list the scores are gone: the moves stand in for them"""
        a("moveq #0,d2")
        if keep_pushes:
            a("movl a5,a2", "movw %d(a7),d2" % LEFT, "tstw %d(a7)" % SORTED, "jmi Lse_prs")
        a("lea 1024(a5),a2", "movw %d(a7),d2" % SCAN, "addqw #1,d2")
        if keep_pushes:
            a("Lse_prs:")
        call("_prune_quiets_68k", "a4", "a5", "a2", "d2", ("lea", TH), "#%d" % keep_pushes)
        new_list(0)

    a("Lse_drop:")
    threats("thd")
    prune(0)
    a("jra Lse_rest")

    a("Lse_all:")
    all_quiets("g2")
    a("clrw %d(a7)" % PRUNED, "movw #%d,d0" % NONE, "movw d0,%d(a7)" % LMPC, "movw d0,%d(a7)" % REDM, "movw #3,%d(a7)" % SORTED)
    a("cmpw #%d,d6" % TUNED["LMRD"], "jlt Lse_a1", "jne Lse_a0", "movw #10,%d(a7)" % SORTED)
    a("Lse_a0:", "movw #%d,%d(a7)" % (TUNED["LMRM"] - 1, REDM), "moveq #63,d0", "cmpw d0,d6", "jge Lse_a2", "movw d6,d0")
    a("Lse_a2:", "lslw #6,d0", "movl _search_lmr,a0", "addw d0,a0", "movl a0,%d(a7)" % ROW, "cmpw #4,d6", "jgt Lse_a3", "jra Lse_a4")
    a("Lse_a1:", "movw #10,%d(a7)" % SORTED)
    a("Lse_a4:", "movw d6,d0", "addw d0,d0", "lea Lse_lmp,a0", "movw 0(a0,d0.w),%d(a7)" % LMPC)
    a("Lse_a3:", "movw #63,%d(a7)" % LAST, "movw %d(a7),d0" % OPEN, "jeq Lse_a5")
    # an open node: LEGAL is one less than the count, no late-move pruning
    a("movw #%d,%d(a7)" % (NONE, LMPC), "addw d0,%d(a7)" % LAST, "subqw #1,%d(a7)" % REDM, "addql #1,%d(a7)" % ROW)
    a("Lse_a5:")
    stage("Lse_quiet")
    a("Lse_quiet:", "subqw #1,%d(a7)" % LEFT, "jcs Lse_bad")
    a("subqw #1,%d(a7)" % SORTED, "jmi Lse_sort", "jbsr Lse_pick")
    a("Lse_qm:", "movl d0,%d(a6)" % PD_MOVE, "jbsr _gives_check_68k_r", "movw d0,%d(a7)" % CHECKS, "jne Lse_qx")
    a("movw %d(a7),d0" % LEGAL, "cmpw %d(a7),d0" % LMPC, "jge Lse_late1")
    a("Lse_qr:", "movw %d(a7),d0" % LEGAL, "cmpw %d(a7),d0" % REDM, "jge Lse_reduce")
    a("Lse_qx:", "movl %d(a6),d0" % PD_MOVE)
    tried()
    a("jra Lse_known")
    a("Lse_sort:", "cmpw #-1,%d(a7)" % SORTED, "jne Lse_srt")
    # search.c sort_stable() on what is left. The scores fit in a word (HIST_MAX), so a key is the score and below it four
    # times the moves behind: one order without equals. Insertion, each key going into the place of a score already read; a5
    # then goes on with the sorted moves, which take the place of the keys.
    a("lea 1024(a5),a0", "movl a0,a1", "movl #0x7fffffff,d3", "movl d3,-4(a0)")
    a("movw %d(a7),d1" % SCAN, "addw d1,d1", "addw d1,d1", "movw d1,%d(a7)" % SCAN)
    a("Lse_so1:", "movl (a0)+,d0", "swap d0", "addqw #1,d0", "jmi Lse_so2", "movw d1,d0", "cmpl d0,d3", "jlt Lse_so3", "movl d0,(a1)+", "movl d0,d3")
    a("Lse_so2:", "subqw #4,d1", "jcc Lse_so1", "jra Lse_so6")
    a("Lse_so3:", "movl a1,a2", "movl d3,(a1)+", "subql #4,a2", "jra Lse_so5")
    a("Lse_so4:", "movl d2,4(a2)", "Lse_so5:", "movl -(a2),d2", "cmpl d2,d0", "jgt Lse_so4", "movl d0,4(a2)", "jra Lse_so2")
    a("Lse_so6:", "movl a5,a0", "addw %d(a7),a0" % SCAN, "lea 1024(a5),a5", "movl a5,a1", "movw %d(a7),d1" % LEFT)
    a("Lse_so7:", "movw 2(a1),d0", "negw d0", "movl 0(a0,d0.w),(a1)+", "dbra d1,Lse_so7")
    a("Lse_srt:", "movl (a5)+,d0", "jra Lse_qm")
    # late-move pruning
    a("Lse_late1:", "cmpw #%d,d5" % -MB, "jle Lse_qr")
    threats("thl")
    a("tstl %d(a7)" % TH_NULL, "jne Lse_qr", "tstw %d(a7)" % PRUNED, "jne Lse_l1", "addqw #1,%d(a7)" % PRUNED)
    prune(1)
    a("Lse_l1:")
    squares()
    answers("al", "Lse_qx")
    push("pl", "Lse_qr")
    a("jra Lse_quiet")
    # late-move reductions
    a("Lse_reduce:")
    threats("thr")
    squares()
    answers("ar", "Lse_qx")
    push("pr", "Lse_qx")
    a("lslw #7,d3", "addw d2,d3", "addw d3,d3", "addw d3,d3", "lea _history,a0", "movl 0(a0,d3.w),d0")
    a("movw %d(a7),d2" % LEGAL, "addqw #1,d2", "cmpw %d(a7),d2" % LAST, "jle Lse_r1", "movw %d(a7),d2" % LAST)
    a("Lse_r1:", "moveq #0,d1", "movl %d(a7),a0" % ROW, "movb 0(a0,d2.w),d1", "addw %d(a7),d1" % OPEN)
    a("cmpl #%d,d0" % TUNED["HLMR"], "jle Lse_r2", "subqw #1,d1", "jra Lse_r3", "Lse_r2:", "cmpl #%d,d0" % -TUNED["HLMR"], "jge Lse_r3", "addqw #1,d1")
    a("Lse_r3:", "tstl %d(a7)" % TH_NULL, "jeq Lse_r4", "subqw #1,d1")
    a("Lse_r4:", "tstw d1", "jge Lse_r5", "moveq #0,d1", "Lse_r5:", "movw d6,d2", "subqw #2,d2", "cmpw d2,d1", "jle Lse_r6", "movw d2,d1")
    a("Lse_r6:", "movw d1,%d(a7)" % RED, "movl %d(a6),d0" % PD_MOVE)
    tried()
    tmr = ["tstw %d(a7)" % RED, "jeq Lse_tm1", "moveq #0,d0", "movw %d(a6),d0" % (PD_MOVE + 2), "andw #0x3f80,d0", "lsrw #5,d0"]
    if BEFORE:
        # T_TMR settles the depth, and it is asked of the board after the move. For a plain move that is this one with the man in his new cell and
        # the other side to move (threatens_68k_r and attacked_68k_r read the cells and the other side's men).
        a("tstw %d(a7)" % ASKS, "jle Lse_rd1", "movl d0,d1", "andl #0x%x,d1" % (0x3fc000 & ~(1 << 17)), "jne Lse_rd1")
        if TUNED["TMR"]:
            a("tstw %d(a7)" % RED, "jeq Lse_rd2", "moveq #127,d1", "andw d0,d1", "addw d1,d1", "addw d1,d1", "lea 2(a3,d1.w),a2")
            a("moveq #0,d1", "movw d0,d1", "andw #0x3f80,d1", "lsrw #5,d1", "movl d1,d0", "movw (a2),d2", "movw d2,2(a3,d0.w)", "clrw (a2)")
            a("moveml #<d0,d2,a2>,-(a7)", "bchg #0,%d(a4)" % (B_SIDE + 3), "jbsr _threatens_68k_r", "movw d0,d1", "bchg #0,%d(a4)" % (B_SIDE + 3), "moveml (a7)+,#<d0,d2,a2>")
            a("clrw 2(a3,d0.w)", "movw d2,(a2)", "tstw d1", "jeq Lse_rd3", "clrw %d(a7)" % RED, "Lse_rd3:", "movl %d(a6),d0" % PD_MOVE, "Lse_rd2:")
        a("movw d6,d1", "subqw #1,d1", "subw %d(a7),d1" % RED, "cmpw #%d,d1" % TUNED["RFPD"], "jgt Lse_rd4", "jbsr Lse_before", "bras Lse_rd0")
        a("negl d0", "cmpw d4,d0", "jgt Lse_rdx", "Lse_rdy:", "addqw #1,%d(a7)" % LEGAL, "jra Lse_undone")
        a("Lse_rdx:", "tstw %d(a7)" % RED, "jeq Lse_rdy", "subqb #8,_node_tick")     # above alpha at a reduced depth: searched once more, so made
        a("Lse_rd0:", "movl %d(a6),d0" % PD_MOVE, "Lse_rd4:", "jbsr _make_move_68k_r", "addqw #1,%d(a7)" % LEGAL, "jra Lse_tm1", "Lse_rd1:")
    a("jbsr _make_move_68k_r", "addqw #1,%d(a7)" % LEGAL)
    if TUNED["TMR"]:                                # a move that would be reduced: does its man now threaten one?
        a(*tmr)
        a("jbsr _threatens_68k_r", "jeq Lse_tm1", "clrw %d(a7)" % RED)
    a("Lse_tm1:")
    a("movl d6,d1", "subql #1,d1", "subw %d(a7),d1" % RED, "movl d4,d0", "notl d0", "moveq #0,d2", "movw %d(a7),d3" % CHILD, "jbsr Lse")
    a("negl d0", "cmpw d4,d0", "jle Lse_undo", "tstw %d(a7)" % RED, "jeq Lse_undo")
    a("movl d6,d1", "subql #1,d1", "movl d4,d0", "notl d0", "moveq #0,d2", "movw %d(a7),d3" % CHILD, "jbsr Lse_ask")
    a("negl d0", "jra Lse_undo")

    # ---- one move, searched to depth - 1
    a("Lse_move:", "movl d0,%d(a6)" % PD_MOVE, "jbsr _gives_check_68k_r", "movw d0,%d(a7)" % CHECKS, "movl %d(a6),d0" % PD_MOVE)
    a("Lse_known:", "cmpw #1,d6", "jeq Lse_horizon")
    if BEFORE:
        a("tstw %d(a7)" % ASKS, "jle Lse_kn1", "tstw %d(a7)" % LEGAL, "jmi Lse_kn1", "tstw %d(a7)" % CHECKS, "jne Lse_kn1", "movw d6,d1", "subqw #1,d1", "cmpw #%d,d1" % TUNED["RFPD"], "jgt Lse_kn1", "jbsr Lse_before")
        a("bras Lse_kn0", "addqw #1,%d(a7)" % LEGAL, "negl d0", "jra Lse_undone", "Lse_kn0:", "movl %d(a6),d0" % PD_MOVE, "Lse_kn1:")
    a("jbsr _make_move_68k_r", "addqw #1,%d(a7)" % LEGAL, "jeq Lse_first")
    a("movl d4,d0", "notl d0", "moveq #0,d2", "movw %d(a7),d2" % CHECKS, "movl d6,d1", "subql #1,d1")
    a("movw %d(a7),d3" % CHILD, "jbsr Lse")
    a("Lse_back:", "negl d0")
    a("Lse_undo:", "movl d0,-(a7)", "jbsr _unmake_move_68k_r", "movl (a7)+,d0", "Lse_undone:", "tstl _stop", "jne Lse_halt")
    a("cmpw d5,d0", "jle Lse_next", "cmpw d4,d0", "jgt Lse_over")
    a("Lse_best:", "movl d0,d5", "movl %d(a6),%d(a7)" % (PD_MOVE, BESTM))
    a("Lse_next:", "movl %d(a7),a0" % CONT, "jmp (a0)")
    # one ply from the horizon the quiescence asks the position after the move before the move is made; it comes back one word
    # further when it has made it
    a("Lse_horizon:", "addqw #1,%d(a7)" % LEGAL, "jeq Lse_hfirst", "movl d0,d2", "moveq #0,d0", "movw %d(a7),d0" % CHECKS, "movl d0,a1")
    a("movl d4,d0", "notl d0", "movl d4,d1", "negl d1", "movl d7,a0", "addql #1,a0", "jbsr _qsearch_child_68k_r")
    a("bras Lse_hsame", "jra Lse_back", "Lse_hsame:", "negl d0", "jra Lse_undone")
    a("Lse_hfirst:", "jbsr _make_move_68k_r", "jra Lse_first")

    # ---- an open node: the first move and every one above alpha with the whole window
    def whole(tag):
        """the move made is searched to depth - 1 between alpha and beta"""
        a("lea _pvlen,a0", "movl d7,d0", "addql #1,d0", "movl d0,d1", "addw d1,d1", "addw d1,d1", "movl d0,0(a0,d1)")
        a("movw %d(a7),d0" % BETA, "extl d0", "movl d0,d3", "subl d4,d3", "negl d0", "moveq #0,d2", "movw %d(a7),d2" % CHECKS)
        a("movl d6,d1", "subql #1,d1", "jeq Lse_%sq" % tag, "subql #1,d3", "jeq Lse_%sn" % tag)
        a("movl d4,d3", "negl d3", "movl d3,a0", "movw %d(a7),d3" % CHILD, "jbsr Lsp", "jra Lse_%sb" % tag)
        a("Lse_%sn:" % tag, "movw %d(a7),d3" % CHILD, "jbsr Lse", "jra Lse_%sb" % tag)
        a("Lse_%sq:" % tag, "movl d2,a1", "movl d4,d1", "negl d1", "movl d7,a0", "addql #1,a0", "jbsr Lse_askq")
        a("Lse_%sb:" % tag, "negl d0")

    a("Lse_first:")
    whole("wf")
    a("jra Lse_undo")
    a("Lse_halt:", "tstw %d(a7)" % OPEN, "jeq Lse_ret0", "tstw %d(a7)" % LEGAL, "jeq Lse_ret0", "cmpw d4,d0", "jle Lse_ret0")
    a("cmpw %d(a7),d0" % BETA, "jge Lse_ret0", "jra Lse_wide")     # stopped: the C asks once more all the same
    a("Lse_over:", "tstw %d(a7)" % OPEN, "jeq Lse_cut", "tstw %d(a7)" % LEGAL, "jeq Lse_raise")
    a("cmpw %d(a7),d0" % BETA, "jge Lse_short")
    a("Lse_wide:", "movl %d(a6),d0" % PD_MOVE, "jbsr _make_move_68k_r")
    whole("ww")
    a("movl d0,-(a7)", "jbsr _unmake_move_68k_r", "movl (a7)+,d0", "tstl _stop", "jne Lse_ret0")
    a("cmpw d5,d0", "jle Lse_next", "cmpw d4,d0", "jle Lse_best", "jra Lse_raise")
    a("Lse_short:", "lea _pvlen,a0", "movl d7,d1", "addql #1,d1", "movl d1,d2", "addw d2,d2", "addw d2,d2", "movl d1,0(a0,d2)")
    a("Lse_raise:", "movl d0,d4", "movl d0,d5", "movl %d(a6),%d(a7)" % (PD_MOVE, BESTM))
    call("_search_line", "d7", ("l", BESTM))
    a("cmpw %d(a7),d4" % BETA, "jlt Lse_next", "jra Lse_cut1")

    # ---- the head of an open node
    a("Lsp:", "moveml #<a5,a6,d4,d5,d6,d7>,-(a7)", "lea %d(a7),a7" % -FRAME)
    a("lea 16(a6),a6", "addql #1,d7", "movl d0,d4", "movl d1,d6", "movw a0,%d(a7)" % BETA)
    a("movw d2,%d(a7)" % INCHECK, "movw d3,%d(a7)" % FLAGS, "orw #256,d3", "movw d3,%d(a7)" % CHILD, "clrl %d(a7)" % EXT, "movw #-1,%d(a7)" % OPEN)
    a("lea _pvlen,a0", "movl d7,d0", "addw d0,d0", "addw d0,d0", "movl d7,0(a0,d0)")
    a("addqb #8,_node_tick", "jcc Lsp_np", "addl #32,_nodes+4", "jcc Lsp_nc", "addql #1,_nodes")
    a("Lsp_nc:", "movl _qs_env+48,a0", "jsr (a0)")
    a("Lsp_np:", "tstl _stop", "jne Lse_ret0", "cmpl _search_stack_floor,a7", "jcs Lse_leaf")
    a("clrl %d(a6)" % PD_BEST)
    call("_search_drawn", "a4")
    a("tstl d0", "jne Lse_ret0")
    a("movl #%d,d0" % -MATE, "addl d7,d0", "cmpl d0,d4", "jge Lsp_m1", "movl d0,d4")
    a("Lsp_m1:", "movw #%d,d0" % (MATE - 1), "subw d7,d0", "cmpw %d(a7),d0" % BETA, "jge Lsp_m2", "movw d0,%d(a7)" % BETA)
    a("Lsp_m2:", "movl d4,d0", "cmpw %d(a7),d4" % BETA, "jge Lse_ret", "cmpw #%d,d7" % (MAX_PLY - 4), "jge Lse_leaf")
    a("movw d4,%d(a7)" % ALPHA0, "lea %d(a7),a0" % TRIED, "movl a0,%d(a7)" % TRIEDP, "clrl %d(a7)" % TH_NULL, "clrl %d(a7)" % TH_KNOWN)
    a("tstw %d(a7)" % INCHECK, "jeq Lsp_nx", "movl _root_depth,d0", "addl d0,d0", "addql #8,d0", "cmpl d0,d7", "jge Lsp_nx", "addql #1,d6")
    a("Lsp_nx:")
    a("movl %d(a4),d0" % B_KEY_LO, *bucket, "movl a0,%d(a7)" % SLOT)
    a("clrl %d(a7)" % TT0, "clrw %d(a7)" % STATIC, "movl %d(a4),d0" % B_KEY_HI)
    a("cmpl (a0),d0", "jne Lsp_p1", "tstb %d(a0)" % BOUND, "jne Lsp_hit")
    a("Lsp_p1:", "lea %d(a0),a0" % NEXT, "cmpl (a0),d0", "jne Lsp_miss", "tstb %d(a0)" % BOUND, "jeq Lsp_miss")
    a("Lsp_hit:", *known, "tstw %d(a7)" % INCHECK, "jne Lsp_iid", "movw 10(a0),%d(a7)" % STATIC, "jra Lsp_iid")
    a("Lsp_miss:", "tstw %d(a7)" % INCHECK, "jne Lsp_iid", "jbsr _net_eval_68k_r", "movw d0,%d(a7)" % STATIC)
    a("Lsp_iid:", "tstl %d(a7)" % TT0, "jne Lse_picker", "cmpw #5,d6", "jlt Lse_picker")
    # no move from the table: a search of this node two plies shallower finds one
    a("lea _pvlen,a0", "movl d7,d0", "addw d0,d0", "addw d0,d0", "movl d7,0(a0,d0)")
    a("moveq #0,d2", "movw %d(a7),d2" % INCHECK, "moveq #0,d3", "movb %d(a7),d3" % (FLAGS + 1))
    a("movl d4,d0", "movl d6,d1", "subql #2,d1", "movw %d(a7),a0" % BETA, "subql #1,d7", "lea -16(a6),a6")
    a("movl a0,d5", "subl d4,d5", "subql #1,d5", "jeq Lsp_i1", "jbsr Lsp", "jra Lsp_i2", "Lsp_i1:", "jbsr Lse")
    a("Lsp_i2:", "addql #1,d7", "lea 16(a6),a6", "tstl _stop", "jne Lse_ret0", "movl %d(a6),%d(a7)" % (PD_BEST, TT0), "jra Lse_picker")

    # ---- the lists that few nodes reach
    a("Lse_evade:")
    # gen_legal() and score_moves(). a5 goes through the moves, LAST counts them; a score waits in its place for the exchange
    call("_check_info_68k", "a4", ("lea", CI))
    call("_gen_evasions_68k", "a4", ("lea", CI), ("lea", MOVES))
    a("tstl d0", "jpl Lse_e0")
    call("_gen_legal_ci", "a4", ("lea", CI), ("lea", MOVES))
    a("Lse_e0:")
    new_list()
    a("movw %d(a7),%d(a7)" % (SCAN, LAST), "jmi Lse_e9")
    a("Lse_e1:", "movl (a5)+,d0", "cmpl %d(a7),d0" % TTM, "jeq Lse_ett", "movl d0,d1", "andl #0x3c000,d1", "jne Lse_esp")
    a("cmpl (a6),d0", "jeq Lse_ek1", "cmpl 4(a6),d0", "jeq Lse_ek2", "cmpl %d(a7),d0" % CM, "jeq Lse_ecm")
    a("moveq #127,d1", "andw d0,d1", "addw d1,d1", "addw d1,d1", "movw 2(a3,d1.w),d1", "lslw #8,d1", "addw d1,d1")
    a("lsrw #5,d0", "andw #0x1fc,d0", "addw d0,d1", "lea _history,a0", "movl 0(a0,d1.w),d1")
    a("Lse_eput:", "movl d1,1020(a5)")
    a("Lse_enx:", "subqw #1,%d(a7)" % LAST, "jcc Lse_e1", "lea %d(a7),a5" % MOVES)
    a("Lse_e9:")
    stage("Lse_ev")
    a("Lse_ev:", "subqw #1,%d(a7)" % LEFT, "jcs Lse_end", "jbsr Lse_pick")
    tried_if_quiet("evc")
    a("jra Lse_move")
    # the bands of search.c: the move of the table, killers, countermove; a capture with its victim and its man; promotions
    for tag, v in (("ett", 2000000000), ("ek1", 900000000), ("ek2", 899999999), ("ecm", 899999998), ("equ", 1500000000), ("eun", -1100000000)):
        a("Lse_%s:" % tag, "movl #%d,d1" % v, "jra Lse_eput")
    a("Lse_esp:", "movl d0,d2", "andl #0x1c000,d2", "jeq Lse_eca", "cmpl #0x14000,d2", "jne Lse_eun", "btst #17,d0", "jeq Lse_equ")
    a("Lse_eca:", "moveq #1,d3", "btst #18,d0", "jne Lse_eep", "movw d0,d1", "andw #0x3f80,d1", "lsrw #5,d1", "movw 2(a3,d1.w),d3", "andw #7,d3")
    a("Lse_eep:", "moveq #127,d1", "andw d0,d1", "addw d1,d1", "addw d1,d1", "movw 2(a3,d1.w),d1", "andw #7,d1")
    a("movw d3,-(a7)", "cmpw d1,d3", "sge 1(a7)")               # the values rise with the kinds: no exchange for a victim worth as much
    a("lslw #4,d3", "subw d1,d3", "extl d3", "tstl d2", "jeq Lse_enp", "addl #1000,d3", "sf 1(a7)", "Lse_enp:")
    a("addl #1000000000,d3", "movl d3,1020(a5)", "tstb 1(a7)", "addql #2,a7", "jne Lse_enx")
    a("moveq #0,d1", "jbsr _see_ge_68k_r", "tstl d0", "jne Lse_enx", "subl #2000000000,1020(a5)", "jra Lse_enx")
    a("Lse_bad:", "movw %d(a7),%d(a7)" % (NBAD + 2, LEFT), "lea %d(a7),a5" % ASIDE)
    stage("Lse_bn")
    a("Lse_bn:", "subqw #4,%d(a7)" % LEFT, "jcs Lse_under", "movl (a5)+,d0", "movl d0,%d(a6)" % PD_MOVE)
    a("jbsr _legal_not_in_check_68k_r", "tstl d0", "jeq Lse_bn", "movl %d(a6),d0" % PD_MOVE, "jra Lse_move")
    a("Lse_under:", "movw %d(a7),%d(a7)" % (NUND + 2, LEFT), "lea %d(a7),a5" % (ASIDE + 1024))
    stage("Lse_un")
    a("Lse_un:", "subqw #1,%d(a7)" % LEFT, "jcs Lse_end", "movl -(a5),d0", "jra Lse_move")

    # ---- the end of the node
    a("Lse_end:", "cmpw #-32000,d5", "jeq Lse_nomove", "tstw %d(a7)" % FAILH, "jne Lse_zug")
    a("movl %d(a7),%d(a6)" % (BESTM, PD_BEST), "moveq #1,d1", "tstw %d(a7)" % OPEN, "jeq Lse_store")
    a("cmpw %d(a7),d5" % ALPHA0, "jle Lse_store", "moveq #3,d1", "jra Lse_store")
    a("Lse_zug:", "addql #1,d6", "clrw %d(a7)" % FAILH, "movw #257,%d(a7)" % CHILD, "jra Lse_picker")
    a("Lse_nomove:", "tstw %d(a7)" % INCHECK, "jeq Lse_ret0", "movl #%d,d0" % -MATE, "addl d7,d0", "jra Lse_ret")
    a("Lse_cut:", "movl d0,d5", "movl %d(a6),%d(a7)" % (PD_MOVE, BESTM))
    a("Lse_cut1:", "movl %d(a7),d0" % BESTM, "movl d0,%d(a6)" % PD_BEST, "movl d0,d1", "andl #0x3c000,d1", "jne Lse_cs")
    # update_quiet_stats() with History2, without the continuation history: d0 the move, d4 the size of the bonus, a5 the
    # history. The node is over, so d4 and a5 are free. An entry stays within +-HIST_MAX (16,384) and a bonus within
    # 3,872: words, one MULS, and the quotient by HIST_MAX rounded towards 0 as the C has it.
    a("cmpl (a6),d0", "jeq Lse_u1", "movl (a6),4(a6)", "movl d0,(a6)", "Lse_u1:")
    a("movl %d(a6),d1" % (PD_MOVE - 16), "jeq Lse_u2")
    a("andw #0x3f80,d1", "lsrw #5,d1", "movw 2(a3,d1.w),d2", "lsrw #2,d1", "andw #15,d2", "lslw #7,d2", "addw d1,d2", "addw d2,d2", "addw d2,d2")
    a("lea _countermove,a0", "movl d0,0(a0,d2.w)")
    a("Lse_u2:", "moveq #11,d4", "cmpw d4,d6", "jge Lse_u3", "movw d6,d4", "Lse_u3:", "addw d4,d4", "lea Lse_bonus,a0", "movw 0(a0,d4.w),d4")
    a("lea _history,a5")

    def entry():
        """a0 = the place of the quiet move d0 in the history, d1 = what stands there (its lower word, with the flags)"""
        a("moveq #127,d1", "andw d0,d1", "addw d1,d1", "addw d1,d1", "movw 2(a3,d1.w),d1", "lslw #8,d1", "addw d1,d1")
        a("lsrw #5,d0", "andw #0x1fc,d0", "addw d0,d1", "lea 0(a5,d1.w),a0", "movw 2(a0),d1")

    def decay(tag):
        """d1 less d1 * d4 / 16,384"""
        a("jeq Lse_%s" % tag, "movw d1,d2", "muls d4,d2", "jpl Lse_%sp" % tag, "addl #16383,d2", "Lse_%sp:" % tag, "lsll #2,d2", "swap d2", "subw d2,d1")
        a("Lse_%s:" % tag)

    entry()
    decay("u4")
    a("addw d4,d1", "extl d1", "movl d1,(a0)")
    a("lea %d(a7),a1" % TRIED, "movl %d(a7),a2" % TRIEDP, "jra Lse_u7")
    a("Lse_u5:", "movl (a1)+,d0", "cmpl %d(a7),d0" % BESTM, "jeq Lse_u7")
    entry()
    decay("u6")
    a("subw d4,d1", "extl d1", "movl d1,(a0)")
    a("Lse_u7:", "cmpl a2,a1", "jcs Lse_u5")
    a("Lse_cs:", "moveq #2,d1")
    a("Lse_store:")                                 # tt_store(): bestmove is never 0
    a("movl %d(a7),a0" % SLOT, "movl %d(a4),d0" % B_KEY_HI, "lea %d(a0),a1" % NEXT, "movb _tt_age+3,d2", "moveq #0,d3")
    if TT12:                                        # the depth is kept up to 63; d4 the age of the first entry
        a("cmpw #63,d6", "jle Lse_s0", "moveq #63,d6", "Lse_s0:", "movb 4(a0),d3", "lsrw #2,d3", "movb 5(a0),d4", "andb #0xe0,d4")
    else:
        a("movb 12(a0),d3")
    a("cmpl (a0),d0", "jne Lse_s1", "tstb %d(a0)" % BOUND, "jeq Lse_s1", "cmpw d3,d6", "jge Lse_put", "cmpb %s,d2" % age, "jne Lse_put", "cmpb #3,d1", "jeq Lse_put", "movl a1,a0", "jra Lse_put")
    a("Lse_s1:", "cmpl (a1),d0", "jne Lse_s2", "tstb %d(a1)" % BOUND, "jeq Lse_s2", "movl a1,a0", "jra Lse_put")
    a("Lse_s2:", "cmpb %s,d2" % age, "jne Lse_s3", "cmpw d3,d6", "jge Lse_s3", "movl a1,a0", "jra Lse_put")
    a("Lse_s3:", *["movl (a0)+,(a1)+"] * (NEXT // 4), "lea -%d(a0),a0" % NEXT)
    a("Lse_put:", "movl d0,(a0)+")
    if TT12:                                        # depth and bound, the age, the move in one long word
        a("lslw #2,d6", "orb d1,d6", "lslw #8,d6", "orb d2,d6", "swap d6", "clrw d6", "orl %d(a7),d6" % BESTM, "movl d6,(a0)+", "movw d5,d0")
    else:
        a("movl %d(a7),(a0)+" % BESTM, "movw d5,d0")
    a("cmpw #%d,d0" % MB, "jlt Lse_m1", "addw d7,d0", "jra Lse_m2", "Lse_m1:", "cmpw #%d,d0" % -MB, "jgt Lse_m2", "subw d7,d0")
    a("Lse_m2:", "movw d0,(a0)+", "movw %d(a7),(a0)+" % STATIC, *(() if TT12 else ("movb d6,(a0)+", "movb d1,(a0)+", "movb d2,(a0)")))
    a("movl d5,d0")
    a("Lse_ret:", "lea %d(a7),a7" % FRAME, "moveml (a7)+,#<a5,a6,d4,d5,d6,d7>", "rts")
    a("Lse_ret0:", "moveq #0,d0", "jra Lse_ret")

    # what a pawn before its promotion leaves to the general routines
    for tag in rare:
        a("Lse_%sr:" % tag)
        call("_gen_legal_ci", "a4", ("lea", CI), ("lea", MOVES))
        pick_quiets()
        a("jra Lse_%s" % tag)

    # ---- pick_stable() from a5, SCAN moves behind the first: the best in d0. The others keep their places: at the front
    # a5 goes on, elsewhere a 0 stays for the move (prune_quiets_68k passes over it) and a score below all others.
    a("Lse_pick:", "movw %d(a7),d0" % (SCAN + 4), "lea 1024(a5),a0", "subqw #1,d0", "jlt Lse_pk0", "movl (a0)+,d2", "movl a0,a1")
    a("Lse_pk1:", "cmpl (a0)+,d2", "dblt d0,Lse_pk1", "jge Lse_pk2", "movl a0,a1", "movl -4(a0),d2", "dbra d0,Lse_pk1")
    a("Lse_pk2:", "lea -1028(a1),a0", "cmpl a5,a0", "jeq Lse_pk0")
    a("moveb #0x80,-4(a1)", "movl (a0),d0", "clrl (a0)", "rts")
    a("Lse_pk0:", "subqw #1,%d(a7)" % (SCAN + 4), "movl (a5)+,d0", "rts")

    if BEFORE:
        before(a)
    a("Lse_rfp:", ".word " + ",".join(str(TUNED["RFP"] * d) for d in range(TUNED["RFPD"] + 1)))
    a("Lse_raz:", ".word " + ",".join(str(TUNED["RAZ"] * d) for d in range(TUNED["RAZD"] + 1)))
    a("Lse_bonus:", ".word " + ",".join(str(32 * d * d) for d in range(12)))
    a("Lse_lmp:", ".word 0," + ",".join(str(TUNED["LMP%d" % d]) for d in range(1, 5)))
    return "\n".join(L) + "\n" + (threatens() if TUNED["TMR"] else "")
