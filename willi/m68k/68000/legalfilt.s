| Written for the 68000 by m68k/gen/native000.py (gen_asm68k.py); do not edit.
| legal_filter_68k(b, ci, pseudo, n, moves): movegen.c legal_filter_c(), the same list; moves may be pseudo.
| A position with an en-passant square goes to the C, so no loop asks for that flag. The king is lifted
| once for all its moves. In check a move is asked first for its target.
| a2 pseudo, a3 moves, a4 the board, a5 the low word of the king cell, a6 the enemy side; d2 the checker << 7,
| d3 0x3f80, d5 the move, d6 the king square, d7 the count.
	.text
	.align 1
	.globl _legal_filter_68k
_legal_filter_68k:
	movl 4(a7),a0
	cmpw #127,1566(a0)
	jne _legal_filter_c
	moveml #<a2,a3,a4,a5,a6,d2,d3,d4,d5,d6,d7>,-(a7)
	movl a0,a4
	movl 52(a7),a1
	movl 56(a7),a2
	movl 60(a7),d7
	movl 64(a7),a3
	movl a3,-(a7)
	subqw #1,d7
	jlt Llf_none
	moveq #1,d0
	movl d0,a6
	moveq #0,d6
	movw 906(a4),d6
	tstb 899(a4)
	jeq Llf_w
	subl a6,a6
	movw 910(a4),d6
Llf_w:
	movl d6,d0
	addw d0,d0
	addw d0,d0
	lea 194(a4),a5
	addl d0,a5
	movw (a5),-(a7)
	clrw (a5)
	tstl (a1)
	jne Llf_check
	tstl 8(a1)
	jne Llf_pins
	moveq #127,d3
Llf_n:
	movl (a2)+,d5
	movw d5,d4
	andw d3,d4
	cmpw d6,d4
	jeq Llf_nk
	movl d5,(a3)+
Llf_nn:
	dbra d7,Llf_n
Llf_end:
	movw (a7)+,(a5)
Llf_none:
	movl a3,d0
	subl (a7)+,d0
	asrl #2,d0
	moveml (a7)+,#<a2,a3,a4,a5,a6,d2,d3,d4,d5,d6,d7>
	rts
Llf_nk:
	moveq #0,d0
	movw d5,d0
	andw #0x3f80,d0
	lsrw #7,d0
	movl a6,d1
	movl a4,a1
	jbsr _attacked_68k_r
	tstw d0
	jne Llf_nn
	movl d5,(a3)+
	jra Llf_nn
Llf_pins:
	moveq #127,d3
Llf_p:
	movl (a2)+,d5
	moveq #0,d4
	movw d5,d4
	andw d3,d4
	cmpw d6,d4
	jeq Llf_pk
	movl 8(a1),d0
	lea 12(a1),a0
	subqw #1,d0
Llf_pp:
	cmpl (a0)+,d4
	jeq Llf_pq
	dbra d0,Llf_pp
	jra Llf_pfree
Llf_pq:
	movl 28(a0),d1
	moveq #0,d0
	movw d5,d0
	andw #0x3f80,d0
	lsrw #7,d0
	subl d6,d0
	lea _dir_between+119,a0
	cmpb 0(a0,d0),d1
	jne Llf_pn
Llf_pfree:
	movl d5,(a3)+
Llf_pn:
	dbra d7,Llf_p
	jra Llf_end
Llf_pk:
	moveq #0,d0
	movw d5,d0
	andw #0x3f80,d0
	lsrw #7,d0
	movl a6,d1
	movl a4,a1
	jbsr _attacked_68k_r
	movl 58(a7),a1
	tstw d0
	jne Llf_pn
	movl d5,(a3)+
	jra Llf_pn
Llf_check:
	movw #0x3f80,d3
	moveq #-1,d2
	moveq #1,d0
	cmpl (a1),d0
	jne Llf_c
	movl 4(a1),d1
	movw d1,d2
	lslw #7,d2
	subl d6,d1
	lea _dir_between+119,a0
	movb 0(a0,d1),d0
	jeq Llf_c
	extw d0
	cmpw d0,d1
	jne Llf_line
Llf_c:
	movl (a2)+,d5
	movw d5,d4
	andw d3,d4
	cmpw d2,d4
	jeq Llf_hit
	moveq #127,d4
	andw d5,d4
	cmpw d6,d4
	jeq Llf_ck
Llf_cn:
	dbra d7,Llf_c
	jra Llf_end
Llf_hit:
	moveq #127,d4
	andl d5,d4
	cmpw d6,d4
	jeq Llf_ck
	movl 58(a7),a1
	tstl 8(a1)
	jeq Llf_ca
	movl 8(a1),d0
	lea 12(a1),a0
	subqw #1,d0
Llf_cp:
	cmpl (a0)+,d4
	jeq Llf_cq
	dbra d0,Llf_cp
	jra Llf_cfree
Llf_cq:
	movl 28(a0),d1
	moveq #0,d0
	movw d5,d0
	andw #0x3f80,d0
	lsrw #7,d0
	subl d6,d0
	lea _dir_between+119,a0
	cmpb 0(a0,d0),d1
	jne Llf_cn
Llf_cfree:
Llf_ca:
	movl d5,(a3)+
	dbra d7,Llf_c
	jra Llf_end
Llf_ck:
	moveq #0,d0
	movw d5,d0
	andw #0x3f80,d0
	lsrw #7,d0
	movl a6,d1
	movl a4,a1
	jbsr _attacked_68k_r
	tstw d0
	jne Llf_cn
	movl d5,(a3)+
	jra Llf_cn
Llf_line:
	swap d2
	movw d0,d2
	swap d2
Llf_l0:
	lea _dir_between+119,a0
	subl d6,a0
	movl d2,d1
	swap d1
Llf_l:
	movl (a2)+,d5
	moveq #0,d4
	movw d5,d4
	andw d3,d4
	cmpw d2,d4
	jeq Llf_lhit
	lsrw #7,d4
	cmpb 0(a0,d4),d1
	jeq Llf_lon
Llf_lf:
	moveq #127,d4
	andw d5,d4
	cmpw d6,d4
	jeq Llf_lk
Llf_ln:
	dbra d7,Llf_l
	jra Llf_end
Llf_lon:
	movw d2,d0
	lsrw #7,d0
	subw d4,d0
	extl d0
	lea _dir_between+119,a1
	cmpb 0(a1,d0),d1
	jne Llf_lf
Llf_lhit:
	moveq #127,d4
	andl d5,d4
	cmpw d6,d4
	jeq Llf_lk
	movl 58(a7),a1
	tstl 8(a1)
	jeq Llf_la
	movl 8(a1),d0
	lea 12(a1),a0
	subqw #1,d0
Llf_lp:
	cmpl (a0)+,d4
	jeq Llf_lq
	dbra d0,Llf_lp
	jra Llf_lfree
Llf_lq:
	movl 28(a0),d1
	moveq #0,d0
	movw d5,d0
	andw #0x3f80,d0
	lsrw #7,d0
	subl d6,d0
	lea _dir_between+119,a0
	cmpb 0(a0,d0),d1
	jne Llf_lx
Llf_lfree:
Llf_la:
	movl d5,(a3)+
Llf_lx:
	dbra d7,Llf_l0
	jra Llf_end
Llf_lk:
	moveq #0,d0
	movw d5,d0
	andw #0x3f80,d0
	lsrw #7,d0
	movl a6,d1
	movl a4,a1
	jbsr _attacked_68k_r
	tstw d0
	jne Llf_lx
	movl d5,(a3)+
	jra Llf_lx
