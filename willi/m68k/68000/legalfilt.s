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
	jbsr Llf_king
	jgt Llf_nn
	jeq Llf_nka
	moveq #0,d0
	movw d5,d0
	andw #0x3f80,d0
	lsrw #7,d0
	movl a6,d1
	movl a4,a1
	jbsr _attacked_68k_r
	tstw d0
	jne Llf_nn
Llf_nka:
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
	jbsr Llf_king
	jgt Llf_pn
	jeq Llf_pka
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
Llf_pka:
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
	jbsr Llf_king
	jgt Llf_cn
	jeq Llf_cka
	moveq #0,d0
	movw d5,d0
	andw #0x3f80,d0
	lsrw #7,d0
	movl a6,d1
	movl a4,a1
	jbsr _attacked_68k_r
	tstw d0
	jne Llf_cn
Llf_cka:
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
	jbsr Llf_king
	jgt Llf_lx
	jeq Llf_lka
	moveq #0,d0
	movw d5,d0
	andw #0x3f80,d0
	lsrw #7,d0
	movl a6,d1
	movl a4,a1
	jbsr _attacked_68k_r
	tstw d0
	jne Llf_lx
Llf_lka:
	movl d5,(a3)+
	jra Llf_lx
| Llf_king: the king move d5, one of a list. d0 = 0 legal, 1 not, -1 not decided here (castling, a single king move,
| many enemy men). a4 the board, d6 the square of the king, a2 the moves behind this one, d7 their number; the high
| word of d7 keeps the squares found: 0 before the pass, then 0x100 and a bit for each attacked square; negative: too many
| enemy men for a pass. d1, a0 changed.
Llf_king:
	tstl d7
	jmi Llf_kold
	moveq #0,d0
	movw d5,d0
	andw #0x3f80,d0
	lsrw #7,d0
	subw d6,d0
	lea Llf_bits+17,a0
	movb 0(a0,d0.w),d0
	jeq Llf_kold
	swap d7
	tstw d7
	jne Llf_known
	swap d7
	lea 1046(a4),a0
	tstb 899(a4)
	jeq Llf_kc
	subql #4,a0
Llf_kc:
	cmpw #8,(a0)
	jgt Llf_knever
	tstw d7
	jeq Llf_kold
	movl (a2),d1
	eorw d5,d1
	andw #127,d1
	jne Llf_kold
| the pass: a0 the enemy list, a1 king_reach + 119 - the king, a2 cells on a line, a3 the low word of the first cell,
| a4 dir_between + 119 - the king, a5 the rows, a6 the cell of the king; d0 the square of a man, d1 scratch, d2 the men
| left, d3 four times his square, then his cell, d4 his squares, d5 those found
	moveml #<a0,a1,a2,a3,a5,a6,d0,d2,d3,d4,d5>,-(a7)
	movl a4,-(a7)
	lea 194(a4),a3
	movw (a0),d2
	lea 976(a4),a0
	tstb 899(a4)
	jeq Llf_kd
	lea 912(a4),a0
Llf_kd:
	movw d6,d0
	addw d0,d0
	addw d0,d0
	lea 0(a3,d0.w),a6
	movw (a6),-(a7)
	clrw (a6)
	lea _king_reach+119,a1
	subl d6,a1
	lea _dir_between+119,a4
	subl d6,a4
	lea Llf_rows,a5
	moveq #0,d5
	subqw #1,d2
Llf_km:
	movl (a0)+,d0
	movw d0,d3
	addw d3,d3
	addw d3,d3
	movw 0(a3,d3.w),d1
	addw d1,d1
	movw 0(a5,d1.w),d1
	jmi Llf_kline
	addw d0,d1
	orb 0(a1,d1.w),d5
	dbra d2,Llf_km
Llf_kend:
	movw (a7)+,(a6)
	movl (a7)+,a4
	movw d5,d1
	moveml (a7)+,#<a0,a1,a2,a3,a5,a6,d0,d2,d3,d4,d5>
	swap d7
	movw d1,d7
	orw #0x100,d7
Llf_known:
	andb d7,d0
	swap d7
	tstb d0
	jne Llf_kno
	moveq #0,d0
	rts
Llf_kno:
	moveq #1,d0
	rts
Llf_knever:
	orl #0x80000000,d7
Llf_kold:
	moveq #-1,d0
	rts
| a line piece: from each of its squares not yet known to be attacked back to the piece
Llf_kline:
	andw #0x7fff,d1
	addw d0,d1
	movb 0(a1,d1.w),d4
	movb d5,d1
	notb d1
	andb d1,d4
	jeq Llf_kn
	extl d3
	addl a3,d3
	lsrb #1,d4
	jcc Llf_k0
	movb -1(a4,d0.w),d1
	extw d1
	addw d1,d1
	addw d1,d1
	lea 4(a6),a2
Llf_kw0:
	addw d1,a2
	tstw (a2)
	jeq Llf_kw0
	cmpl d3,a2
	jne Llf_k0
	orb #1,d5
Llf_k0:
	lsrb #1,d4
	jcc Llf_k1
	movb 1(a4,d0.w),d1
	extw d1
	addw d1,d1
	addw d1,d1
	lea -4(a6),a2
Llf_kw1:
	addw d1,a2
	tstw (a2)
	jeq Llf_kw1
	cmpl d3,a2
	jne Llf_k1
	orb #2,d5
Llf_k1:
	lsrb #1,d4
	jcc Llf_k2
	movb -16(a4,d0.w),d1
	extw d1
	addw d1,d1
	addw d1,d1
	lea 64(a6),a2
Llf_kw2:
	addw d1,a2
	tstw (a2)
	jeq Llf_kw2
	cmpl d3,a2
	jne Llf_k2
	orb #4,d5
Llf_k2:
	lsrb #1,d4
	jcc Llf_k3
	movb 16(a4,d0.w),d1
	extw d1
	addw d1,d1
	addw d1,d1
	lea -64(a6),a2
Llf_kw3:
	addw d1,a2
	tstw (a2)
	jeq Llf_kw3
	cmpl d3,a2
	jne Llf_k3
	orb #8,d5
Llf_k3:
	lsrb #1,d4
	jcc Llf_k4
	movb -15(a4,d0.w),d1
	extw d1
	addw d1,d1
	addw d1,d1
	lea 60(a6),a2
Llf_kw4:
	addw d1,a2
	tstw (a2)
	jeq Llf_kw4
	cmpl d3,a2
	jne Llf_k4
	orb #16,d5
Llf_k4:
	lsrb #1,d4
	jcc Llf_k5
	movb 15(a4,d0.w),d1
	extw d1
	addw d1,d1
	addw d1,d1
	lea -60(a6),a2
Llf_kw5:
	addw d1,a2
	tstw (a2)
	jeq Llf_kw5
	cmpl d3,a2
	jne Llf_k5
	orb #32,d5
Llf_k5:
	lsrb #1,d4
	jcc Llf_k6
	movb -17(a4,d0.w),d1
	extw d1
	addw d1,d1
	addw d1,d1
	lea 68(a6),a2
Llf_kw6:
	addw d1,a2
	tstw (a2)
	jeq Llf_kw6
	cmpl d3,a2
	jne Llf_k6
	orb #64,d5
Llf_k6:
	lsrb #1,d4
	jcc Llf_k7
	movb 17(a4,d0.w),d1
	extw d1
	addw d1,d1
	addw d1,d1
	lea -68(a6),a2
Llf_kw7:
	addw d1,a2
	tstw (a2)
	jeq Llf_kw7
	cmpl d3,a2
	jne Llf_k7
	orb #128,d5
Llf_k7:
Llf_kn:
	dbra d2,Llf_km
	jra Llf_kend
| by piece code: the row of king_reach[], bit 15 for a line piece
Llf_rows:
	.word 0,239,478,33485,33724,33963,1434,0
	.word 0,0,478,33485,33724,33963,1434,0
| by the step + 17: the bit of near_steps[], 0 for castling
Llf_bits:
	.byte 128,8,32,0,0,0,0,0,0,0,0,0,0,0,0,0,2,0
	.byte 1,0,0,0,0,0,0,0,0,0,0,0,0,0,16,4,64,0
