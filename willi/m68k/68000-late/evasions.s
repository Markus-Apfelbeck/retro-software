| Written for the 68000 by m68k/gen/native000.py (gen_asm68k.py); do not edit.
| gen_evasions_68k(b, ci, moves): movegen.c gen_legal_ci() for a side in check, the same list; -1, and the list is the
| work of the C, with an en passant square or a pawn before its promotion. In single check a man other than the king has to
| go to the checker or between it and the king, and a pinned man never can: its line meets the other one in the king.
| So no list of all moves is made. One table (givescheck.s) says by the difference of two squares which kinds of men get
| from one to the other on an empty board, and each man is asked for the few squares that matter.
| a1 moves out, a2 the men, a3 the squares wanted, a4 the cell of a1, a5 the table from the square of the man, a6 the table;
| d1 men left, d4 squares left, d5 the square of the man, d6 its code, d7 a bit for each man that is the king or pinned.
	.text
	.align 1
	.globl _gen_evasions_68k
_gen_evasions_68k:
	movl 4(a7),a0
	cmpw #127,1566(a0)
	jeq Lgv_go
	moveq #-1,d0
	rts
Lgv_go:
	moveml #<a2,a3,a4,a5,a6,d2,d3,d4,d5,d6,d7>,-(a7)
	lea -54(a7),a7
	lea 194(a0),a4
	movl 110(a7),a1
	movl 106(a7),a3
	moveq #0,d7
	lea 856(a4),a0
	lea 718(a4),a2
	movw 848(a4),d1
	movl 710(a4),d3
	lea _reach+119,a6
	tstb 705(a4)
	jeq Lgv_w
	lea 64(a2),a2
	movw 852(a4),d1
	movl 714(a4),d3
Lgv_w:
	subqw #1,d1
	movl d3,d0
	addw d0,d0
	addw d0,d0
	movw 0(a0,d0.w),d0
	bset d0,d7
	movl 8(a3),d2
	jeq Lgv_np
	lea 12(a3),a5
	subqw #1,d2
Lgv_pin:
	movl (a5)+,d0
	addw d0,d0
	addw d0,d0
	movw 0(a0,d0.w),d0
	bset d0,d7
	dbra d2,Lgv_pin
Lgv_np:
	moveq #1,d0
	cmpl (a3),d0
	jeq Lgv_one
	moveq #-1,d7
	jra Lgv_men
Lgv_one:
	movl 4(a3),d2
	lea 0(a7),a3
	movw d2,d0
	negw d0
	movw d0,(a3)+
	moveq #0,d4
	lea _dir_between+119,a0
	subl d3,a0
	movb 0(a0,d2),d0
	jeq Lgv_aims
	extw d0
Lgv_l:
	addw d0,d3
	cmpw d2,d3
	jeq Lgv_aims
	movw d3,(a3)
	negw (a3)+
	addqw #1,d4
	jra Lgv_l
Lgv_aims:
	movw d4,16(a7)
Lgv_men:
	moveq #0,d5
Lgv_man:
	movl (a2)+,d5
	movw d5,d0
	addw d0,d0
	addw d0,d0
	movw 0(a4,d0.w),d6
	lsrw #1,d7
	jcs Lgv_king
	moveq #7,d0
	andw d6,d0
	subqw #1,d0
	jeq Lgv_pawn
	movl a6,a5
	addl d5,a5
	lea 0(a7),a3
	movw 16(a7),d4
	movl a1,18(a7)
Lgv_a:
	movw (a3)+,d0
	btst d6,0(a5,d0.w)
	dbne d4,Lgv_a
	jne Lgv_hit
Lgv_n:
	dbra d1,Lgv_man
Lgv_end:
	movl a1,d0
	subl 110(a7),d0
	asrl #2,d0
Lgv_out:
	lea 54(a7),a7
	moveml (a7)+,#<a2,a3,a4,a5,a6,d2,d3,d4,d5,d6,d7>
	rts
Lgv_hit:
	movw d0,d2
	negw d2
	moveq #7,d3
	andw d6,d3
	subqw #2,d3
	jeq Lgv_yes
	movw d2,d3
	subw d5,d3
	lea _dir_between+119,a0
	movb 0(a0,d3.w),d3
	extw d3
	addw d3,d3
	addw d3,d3
	movw d5,d0
	addw d0,d0
	addw d0,d0
	lea 0(a4,d0.w),a0
	movw d2,d0
	addw d0,d0
	addw d0,d0
	extl d0
	addl a4,d0
Lgv_ray:
	addw d3,a0
	cmpl a0,d0
	jeq Lgv_yes
	tstw (a0)
	jeq Lgv_ray
	jra Lgv_a1
Lgv_yes:
	extl d2
	lslw #7,d2
	orw d5,d2
	cmpw 16(a7),d4
	jne Lgv_put
	bset #17,d2
Lgv_put:
	movl d2,(a1)+
Lgv_a1:
	dbra d4,Lgv_c
	jra Lgv_o
Lgv_c:
	movw (a3)+,d0
	btst d6,0(a5,d0.w)
	dbne d4,Lgv_c
	jne Lgv_hit
Lgv_o:
	movl a1,d2
	subl 18(a7),d2
	subql #8,d2
	jlt Lgv_n
	lsrw #2,d2
	addqw #1,d2
	movl 18(a7),a0
	lea 22(a7),a3
	movw d2,d0
Lgv_o1:
	movl (a0)+,(a3)+
	dbra d0,Lgv_o1
	movl 18(a7),a1
	moveq #7,d0
	andw d6,d0
	subqw #2,d0
	lslw #3,d0
	lea Lgv_steps,a5
	addw d0,a5
	moveq #7,d4
Lgv_o2:
	movb (a5)+,d3
	jeq Lgv_o5
	lea 22(a7),a3
	movw d2,-(a7)
Lgv_o3:
	movl (a3)+,d0
	lsrw #7,d0
	andw #127,d0
	subw d5,d0
	lea _dir_between+119,a0
	movb 0(a0,d0.w),d6
	jne Lgv_o6
	movb d0,d6
Lgv_o6:
	cmpb d3,d6
	jne Lgv_o4
	movl -4(a3),(a1)+
Lgv_o4:
	dbra d2,Lgv_o3
	movw (a7)+,d2
Lgv_o5:
	dbra d4,Lgv_o2
	jra Lgv_n
Lgv_pawn:
	tstb 705(a4)
	jne Lgv_black
	cmpw #96,d5
	jcc Lgv_promo
	movw 16(a7),d4
	jeq Lgv_wtake
	subqw #1,d4
	lea 2(a7),a3
	moveq #0,d3
Lgv_w1:
	movw (a3)+,d0
	addw d5,d0
	addw #16,d0
	jeq Lgv_wsingle
	addw #16,d0
	jeq Lgv_wdouble
Lgv_w2:
	dbra d4,Lgv_w1
	btst #0,d3
	jeq Lgv_w3
	movw d5,d0
	addw #16,d0
	extl d0
	lslw #7,d0
	orw d5,d0
	movl d0,(a1)+
Lgv_w3:
	btst #1,d3
	jeq Lgv_wtake
	cmpw #32,d5
	jcc Lgv_wtake
	movw d5,d0
	addw d0,d0
	addw d0,d0
	lea 64(a4),a0
	tstw 0(a0,d0.w)
	jne Lgv_wtake
	movw d5,d0
	addw #32,d0
	extl d0
	lslw #7,d0
	orw d5,d0
	bset #20,d0
	movl d0,(a1)+
Lgv_wtake:
	movw 0(a7),d0
	movw d0,d3
	negw d3
	addw d5,d0
	cmpw #-15,d0
	jeq Lgv_cap
	cmpw #-17,d0
	jeq Lgv_cap
	jra Lgv_n
Lgv_wsingle:
	bset #0,d3
	jra Lgv_w2
Lgv_wdouble:
	bset #1,d3
	jra Lgv_w2
Lgv_black:
	cmpw #32,d5
	jcs Lgv_promo
	movw 16(a7),d4
	jeq Lgv_btake
	subqw #1,d4
	lea 2(a7),a3
	moveq #0,d3
Lgv_b1:
	movw (a3)+,d0
	addw d5,d0
	addw #-16,d0
	jeq Lgv_bsingle
	addw #-16,d0
	jeq Lgv_bdouble
Lgv_b2:
	dbra d4,Lgv_b1
	btst #0,d3
	jeq Lgv_b3
	movw d5,d0
	addw #-16,d0
	extl d0
	lslw #7,d0
	orw d5,d0
	movl d0,(a1)+
Lgv_b3:
	btst #1,d3
	jeq Lgv_btake
	cmpw #96,d5
	jcs Lgv_btake
	movw d5,d0
	addw d0,d0
	addw d0,d0
	lea -64(a4),a0
	tstw 0(a0,d0.w)
	jne Lgv_btake
	movw d5,d0
	addw #-32,d0
	extl d0
	lslw #7,d0
	orw d5,d0
	bset #20,d0
	movl d0,(a1)+
Lgv_btake:
	movw 0(a7),d0
	movw d0,d3
	negw d3
	addw d5,d0
	cmpw #15,d0
	jeq Lgv_cap
	cmpw #17,d0
	jeq Lgv_cap
	jra Lgv_n
Lgv_bsingle:
	bset #0,d3
	jra Lgv_b2
Lgv_bdouble:
	bset #1,d3
	jra Lgv_b2
Lgv_cap:
	extl d3
	lslw #7,d3
	orw d5,d3
	bset #17,d3
	movl d3,(a1)+
	jra Lgv_n
Lgv_promo:
	moveq #-1,d0
	jra Lgv_out
Lgv_king:
	moveq #7,d0
	andw d6,d0
	subqw #6,d0
	jne Lgv_n
	movw d5,d0
	addw d0,d0
	addw d0,d0
	lea 0(a4,d0.w),a0
	moveq #0,d3
	moveq #0,d4
	movl #0x7e00,d6
	tstb 705(a4)
	jeq Lgv_kw
	moveq #0x7e,d6
Lgv_kw:
	movw 4(a0),d0
	jeq Lgv_k0
	btst d0,d6
	jeq Lgv_x0
	orb #1,d4
Lgv_k0:
	orb #1,d3
Lgv_x0:
	movw -4(a0),d0
	jeq Lgv_k1
	btst d0,d6
	jeq Lgv_x1
	orb #2,d4
Lgv_k1:
	orb #2,d3
Lgv_x1:
	movw 64(a0),d0
	jeq Lgv_k2
	btst d0,d6
	jeq Lgv_x2
	orb #4,d4
Lgv_k2:
	orb #4,d3
Lgv_x2:
	movw -64(a0),d0
	jeq Lgv_k3
	btst d0,d6
	jeq Lgv_x3
	orb #8,d4
Lgv_k3:
	orb #8,d3
Lgv_x3:
	movw 60(a0),d0
	jeq Lgv_k4
	btst d0,d6
	jeq Lgv_x4
	orb #16,d4
Lgv_k4:
	orb #16,d3
Lgv_x4:
	movw -60(a0),d0
	jeq Lgv_k5
	btst d0,d6
	jeq Lgv_x5
	orb #32,d4
Lgv_k5:
	orb #32,d3
Lgv_x5:
	movw 68(a0),d0
	jeq Lgv_k6
	btst d0,d6
	jeq Lgv_x6
	orb #64,d4
Lgv_k6:
	orb #64,d3
Lgv_x6:
	movw -68(a0),d0
	jeq Lgv_k7
	btst d0,d6
	jeq Lgv_x7
	orb #128,d4
Lgv_k7:
	orb #128,d3
Lgv_x7:
	movl d3,d0
	jeq Lgv_n
	jbsr _king_steps_68k_r
	movw d5,d2
	lslw #7,d2
	orw d5,d2
	lsrb #1,d0
	jcc Lgv_z0
	moveq #0,d3
	movw d2,d3
	addw #128,d3
	btst #0,d4
	jeq Lgv_y0
	bset #17,d3
Lgv_y0:
	movl d3,(a1)+
Lgv_z0:
	lsrb #1,d0
	jcc Lgv_z1
	moveq #0,d3
	movw d2,d3
	addw #-128,d3
	btst #1,d4
	jeq Lgv_y1
	bset #17,d3
Lgv_y1:
	movl d3,(a1)+
Lgv_z1:
	lsrb #1,d0
	jcc Lgv_z2
	moveq #0,d3
	movw d2,d3
	addw #2048,d3
	btst #2,d4
	jeq Lgv_y2
	bset #17,d3
Lgv_y2:
	movl d3,(a1)+
Lgv_z2:
	lsrb #1,d0
	jcc Lgv_z3
	moveq #0,d3
	movw d2,d3
	addw #-2048,d3
	btst #3,d4
	jeq Lgv_y3
	bset #17,d3
Lgv_y3:
	movl d3,(a1)+
Lgv_z3:
	lsrb #1,d0
	jcc Lgv_z4
	moveq #0,d3
	movw d2,d3
	addw #1920,d3
	btst #4,d4
	jeq Lgv_y4
	bset #17,d3
Lgv_y4:
	movl d3,(a1)+
Lgv_z4:
	lsrb #1,d0
	jcc Lgv_z5
	moveq #0,d3
	movw d2,d3
	addw #-1920,d3
	btst #5,d4
	jeq Lgv_y5
	bset #17,d3
Lgv_y5:
	movl d3,(a1)+
Lgv_z5:
	lsrb #1,d0
	jcc Lgv_z6
	moveq #0,d3
	movw d2,d3
	addw #2176,d3
	btst #6,d4
	jeq Lgv_y6
	bset #17,d3
Lgv_y6:
	movl d3,(a1)+
Lgv_z6:
	lsrb #1,d0
	jcc Lgv_z7
	moveq #0,d3
	movw d2,d3
	addw #-2176,d3
	btst #7,d4
	jeq Lgv_y7
	bset #17,d3
Lgv_y7:
	movl d3,(a1)+
Lgv_z7:
	jra Lgv_n
| the steps of knight, bishop, rook and queen in the order of movegen.c
Lgv_steps:
	.byte 33,31,18,14,-14,-18,-31,-33
	.byte 15,17,-15,-17,0,0,0,0
	.byte 1,-1,16,-16,0,0,0,0
	.byte 1,-1,16,-16,15,-15,17,-17
| king_steps_68k_r: d0 a bit for each step of the king of the side to move that is asked for, in the order of LINE + DIAG;
| back in d0 (a clean long word, with the flags) those to squares that no enemy man attacks, the king lifted from his own. a4 the low
| word of the cell of a1. Nothing else changes. The answer of movegen.c king_move_legal() for each of them.
| With few enemy men or several steps one pass over the men (near_king_attacked()): king_reach[] says which squares beside the king
| a man reaches on an empty board; from a line piece the way is walked. A square that is not asked for counts as attacked at once.
| a0 the enemy list, a1 king_reach + 119 - the king, a2 dir_between + 119 - the king, a3 on a line, a5 the rows, a6 the cell of the
| king; d0 the square of a man, d2 the men left, d3 four times his square, then his cell, d4 his squares, d5 those settled, d6 the king.
	.align 1
	.globl _king_steps_68k_r
_king_steps_68k_r:
	moveml #<a0,a1,a2,a3,a5,a6,d1,d2,d3,d4,d5,d6>,-(a7)
	moveq #0,d5
	movb d0,d5
	notb d5
	moveq #0,d6
	lea 782(a4),a0
	movw 852(a4),d2
	movw 712(a4),d6
	tstb 705(a4)
	jeq Lks_w
	lea -64(a0),a0
	movw 848(a4),d2
	movw 716(a4),d6
Lks_w:
	movw d6,d1
	addw d1,d1
	addw d1,d1
	lea 0(a4,d1.w),a6
	movw (a6),-(a7)
	clrw (a6)
	subqw #1,d2
	cmpw #8,d2
	jcs Lks_pass
	andw #255,d0
	movw d0,d1
	subqw #1,d1
	andw d1,d0
	jeq Lks_few
Lks_pass:
	lea _king_reach+119,a1
	subl d6,a1
	lea _dir_between+119,a2
	subl d6,a2
	lea Lks_rows,a5
Lks_m:
	movl (a0)+,d0
	movw d0,d3
	addw d3,d3
	addw d3,d3
	movw 0(a4,d3.w),d1
	addw d1,d1
	movw 0(a5,d1.w),d1
	jmi Lks_line
	addw d0,d1
	orb 0(a1,d1.w),d5
	dbra d2,Lks_m
Lks_end:
	movw (a7)+,(a6)
	moveq #0,d0
	movb d5,d0
	notb d0
	moveml (a7)+,#<a0,a1,a2,a3,a5,a6,d1,d2,d3,d4,d5,d6>
	tstl d0
	rts
| a line piece: from each of its squares not yet settled back to the piece
Lks_line:
	andw #0x7fff,d1
	addw d0,d1
	movb 0(a1,d1.w),d4
	movb d5,d1
	notb d1
	andb d1,d4
	jeq Lks_n
	extl d3
	addl a4,d3
	lsrb #1,d4
	jcc Lks_k0
	movb -1(a2,d0.w),d1
	extw d1
	addw d1,d1
	addw d1,d1
	lea 4(a6),a3
Lks_v0:
	addw d1,a3
	tstw (a3)
	jeq Lks_v0
	cmpl d3,a3
	jne Lks_k0
	orb #1,d5
Lks_k0:
	lsrb #1,d4
	jcc Lks_k1
	movb 1(a2,d0.w),d1
	extw d1
	addw d1,d1
	addw d1,d1
	lea -4(a6),a3
Lks_v1:
	addw d1,a3
	tstw (a3)
	jeq Lks_v1
	cmpl d3,a3
	jne Lks_k1
	orb #2,d5
Lks_k1:
	lsrb #1,d4
	jcc Lks_k2
	movb -16(a2,d0.w),d1
	extw d1
	addw d1,d1
	addw d1,d1
	lea 64(a6),a3
Lks_v2:
	addw d1,a3
	tstw (a3)
	jeq Lks_v2
	cmpl d3,a3
	jne Lks_k2
	orb #4,d5
Lks_k2:
	lsrb #1,d4
	jcc Lks_k3
	movb 16(a2,d0.w),d1
	extw d1
	addw d1,d1
	addw d1,d1
	lea -64(a6),a3
Lks_v3:
	addw d1,a3
	tstw (a3)
	jeq Lks_v3
	cmpl d3,a3
	jne Lks_k3
	orb #8,d5
Lks_k3:
	lsrb #1,d4
	jcc Lks_k4
	movb -15(a2,d0.w),d1
	extw d1
	addw d1,d1
	addw d1,d1
	lea 60(a6),a3
Lks_v4:
	addw d1,a3
	tstw (a3)
	jeq Lks_v4
	cmpl d3,a3
	jne Lks_k4
	orb #16,d5
Lks_k4:
	lsrb #1,d4
	jcc Lks_k5
	movb 15(a2,d0.w),d1
	extw d1
	addw d1,d1
	addw d1,d1
	lea -60(a6),a3
Lks_v5:
	addw d1,a3
	tstw (a3)
	jeq Lks_v5
	cmpl d3,a3
	jne Lks_k5
	orb #32,d5
Lks_k5:
	lsrb #1,d4
	jcc Lks_k6
	movb -17(a2,d0.w),d1
	extw d1
	addw d1,d1
	addw d1,d1
	lea 68(a6),a3
Lks_v6:
	addw d1,a3
	tstw (a3)
	jeq Lks_v6
	cmpl d3,a3
	jne Lks_k6
	orb #64,d5
Lks_k6:
	lsrb #1,d4
	jcc Lks_k7
	movb 17(a2,d0.w),d1
	extw d1
	addw d1,d1
	addw d1,d1
	lea -68(a6),a3
Lks_v7:
	addw d1,a3
	tstw (a3)
	jeq Lks_v7
	cmpl d3,a3
	jne Lks_k7
	orb #128,d5
Lks_k7:
Lks_n:
	dbra d2,Lks_m
	jra Lks_end
| one square at a time: d4 the steps left, a2 the steps
Lks_few:
	movb d5,d4
	notb d4
	moveq #1,d3
	lea Lks_steps,a2
Lks_f:
	movb (a2)+,d2
	lsrb #1,d4
	jcc Lks_fn
	extw d2
	addw d6,d2
	moveq #0,d0
	movw d2,d0
	moveq #1,d1
	tstb 705(a4)
	jeq Lks_fw
	moveq #0,d1
Lks_fw:
	lea -194(a4),a1
	jbsr _attacked_68k_r
	tstl d0
	jeq Lks_fn
	orb d3,d5
Lks_fn:
	addb d3,d3
	tstb d4
	jne Lks_f
	jra Lks_end
| by piece code: the row of king_reach[], bit 15 for a line piece
Lks_rows:
	.word 0,239,478,33485,33724,33963,1434,0
	.word 0,0,478,33485,33724,33963,1434,0
Lks_steps:
	.byte 1,-1,16,-16,15,-15,17,-17
