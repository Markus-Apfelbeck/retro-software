| Written for the 68000 by m68k/gen/native000.py (gen_asm68k.py); do not edit.
| pieces_en_prise_68k(b, us, squares), best_en_prise_68k(b, us): see.c, the same answers.
| One pass (Lep_men) for both: every enemy man looks outward once, and the first man on each line is asked for
| in d7. For a piece of ours found there the routine in a6 runs: with a1 the low word of its cell, d0 its code.
| a0 the low word of the cell of the enemy man, a3 of a1, a4 the board, a5 the enemy list; d2 four times the way
| of the enemy pawns, d3 us, d4 the men left, d5 the answer, d6 the kind of the enemy man, d7 a bit for each piece
| code asked for (EMPTY and OFF have none).
	.text
	.align 1
	.globl _best_en_prise_68k
_best_en_prise_68k:
	moveml #<a2,a3,a4,a5,a6,d2,d3,d4,d5,d6,d7>,-(a7)
	movl 48(a7),a4
	movl 52(a7),d3
	lea Lep_b,a6
	jbsr Lep_men
	addw d5,d5
	lea Lep_value,a0
	moveq #0,d0
	movw 0(a0,d5),d0
	moveml (a7)+,#<a2,a3,a4,a5,a6,d2,d3,d4,d5,d6,d7>
	rts
	.globl _pieces_en_prise_68k
_pieces_en_prise_68k:
	moveml #<a2,a3,a4,a5,a6,d2,d3,d4,d5,d6,d7>,-(a7)
	movl 48(a7),a4
	movl 52(a7),d3
	lea Lep_l,a6
	jbsr Lep_men
	movl 56(a7),a0
	lea 912(a4),a1
	tstw d3
	jeq Lep_white
	lea 64(a1),a1
Lep_white:
	moveq #0,d0
	tstw d5
	jeq Lep_lx
Lep_ll:
	lsrw #1,d5
	jcc Lep_ln
	movl (a1),(a0)+
	addql #1,d0
Lep_ln:
	addql #4,a1
	tstw d5
	jne Lep_ll
Lep_lx:
	moveml (a7)+,#<a2,a3,a4,a5,a6,d2,d3,d4,d5,d6,d7>
	rts
Lep_value:
	.word 0,0,320,330,500,900,0,0
Lep_men:
	lea 194(a4),a3
	moveq #0,d5
	moveq #0x3c,d7
	moveq #-64,d2
	lea 976(a4),a5
	movw 1046(a4),d4
	tstw d3
	jeq Lep_side
	lslw #8,d7
	moveq #64,d2
	lea 912(a4),a5
	movw 1042(a4),d4
Lep_side:
	subqw #1,d4
Lep_man:
	movl (a5)+,d0
	addw d0,d0
	addw d0,d0
	lea 0(a3,d0),a0
	movw (a0),d6
	moveq #6,d0
	andw d6,d0
	jeq Lep_pawn
	moveq #7,d0
	andw d0,d6
	movw d6,d0
	subqw #2,d0
	jeq Lep_knight
	subqw #4,d0
	jeq Lep_king
	addqw #2,d0
	jeq Lep_lines
	movw 60(a0),d0
	jne Lep_d0
	movw 120(a0),d0
	jne Lep_d0
	movw 180(a0),d0
	jne Lep_d0
	movw 240(a0),d0
	jne Lep_d0
	movw 300(a0),d0
	jne Lep_d0
	movw 360(a0),d0
	jne Lep_d0
	movw 420(a0),d0
	jne Lep_d0
	jra Lep_d0n
Lep_d0:
	btst d0,d7
	jeq Lep_d0n
	moveq #60,d1
	jbsr Lep_ray
Lep_d0n:
	movw -60(a0),d0
	jne Lep_d1
	movw -120(a0),d0
	jne Lep_d1
	movw -180(a0),d0
	jne Lep_d1
	movw -240(a0),d0
	jne Lep_d1
	movw -300(a0),d0
	jne Lep_d1
	movw -360(a0),d0
	jne Lep_d1
	movw -420(a0),d0
	jne Lep_d1
	jra Lep_d1n
Lep_d1:
	btst d0,d7
	jeq Lep_d1n
	moveq #-60,d1
	jbsr Lep_ray
Lep_d1n:
	movw 68(a0),d0
	jne Lep_d2
	movw 136(a0),d0
	jne Lep_d2
	movw 204(a0),d0
	jne Lep_d2
	movw 272(a0),d0
	jne Lep_d2
	movw 340(a0),d0
	jne Lep_d2
	movw 408(a0),d0
	jne Lep_d2
	movw 476(a0),d0
	jne Lep_d2
	jra Lep_d2n
Lep_d2:
	btst d0,d7
	jeq Lep_d2n
	moveq #68,d1
	jbsr Lep_ray
Lep_d2n:
	movw -68(a0),d0
	jne Lep_d3
	movw -136(a0),d0
	jne Lep_d3
	movw -204(a0),d0
	jne Lep_d3
	movw -272(a0),d0
	jne Lep_d3
	movw -340(a0),d0
	jne Lep_d3
	movw -408(a0),d0
	jne Lep_d3
	movw -476(a0),d0
	jne Lep_d3
	jra Lep_d3n
Lep_d3:
	btst d0,d7
	jeq Lep_d3n
	moveq #-68,d1
	jbsr Lep_ray
Lep_d3n:
	cmpw #3,d6
	jeq Lep_end
Lep_lines:
	movw 4(a0),d0
	jne Lep_o0
	movw 8(a0),d0
	jne Lep_o0
	movw 12(a0),d0
	jne Lep_o0
	movw 16(a0),d0
	jne Lep_o0
	movw 20(a0),d0
	jne Lep_o0
	movw 24(a0),d0
	jne Lep_o0
	movw 28(a0),d0
	jne Lep_o0
	jra Lep_o0n
Lep_o0:
	btst d0,d7
	jeq Lep_o0n
	moveq #4,d1
	jbsr Lep_ray
Lep_o0n:
	movw -4(a0),d0
	jne Lep_o1
	movw -8(a0),d0
	jne Lep_o1
	movw -12(a0),d0
	jne Lep_o1
	movw -16(a0),d0
	jne Lep_o1
	movw -20(a0),d0
	jne Lep_o1
	movw -24(a0),d0
	jne Lep_o1
	movw -28(a0),d0
	jne Lep_o1
	jra Lep_o1n
Lep_o1:
	btst d0,d7
	jeq Lep_o1n
	moveq #-4,d1
	jbsr Lep_ray
Lep_o1n:
	movw 64(a0),d0
	jne Lep_o2
	movw 128(a0),d0
	jne Lep_o2
	movw 192(a0),d0
	jne Lep_o2
	movw 256(a0),d0
	jne Lep_o2
	movw 320(a0),d0
	jne Lep_o2
	movw 384(a0),d0
	jne Lep_o2
	movw 448(a0),d0
	jne Lep_o2
	jra Lep_o2n
Lep_o2:
	btst d0,d7
	jeq Lep_o2n
	moveq #64,d1
	jbsr Lep_ray
Lep_o2n:
	movw -64(a0),d0
	jne Lep_o3
	movw -128(a0),d0
	jne Lep_o3
	movw -192(a0),d0
	jne Lep_o3
	movw -256(a0),d0
	jne Lep_o3
	movw -320(a0),d0
	jne Lep_o3
	movw -384(a0),d0
	jne Lep_o3
	movw -448(a0),d0
	jne Lep_o3
	jra Lep_o3n
Lep_o3:
	btst d0,d7
	jeq Lep_o3n
	moveq #-64,d1
	jbsr Lep_ray
Lep_o3n:
Lep_end:
	dbra d4,Lep_man
	rts
Lep_pawn:
	moveq #1,d6
	movw -4(a0,d2.w),d0
	btst d0,d7
	jeq Lep_p0
	lea -4(a0,d2.w),a1
	jsr (a6)
Lep_p0:
	movw 4(a0,d2.w),d0
	btst d0,d7
	jeq Lep_p1
	lea 4(a0,d2.w),a1
	jsr (a6)
Lep_p1:
	dbra d4,Lep_man
	rts
Lep_knight:
	movw 132(a0),d0
	btst d0,d7
	jeq Lep_n0
	lea 132(a0),a1
	jsr (a6)
Lep_n0:
	movw 124(a0),d0
	btst d0,d7
	jeq Lep_n1
	lea 124(a0),a1
	jsr (a6)
Lep_n1:
	movw 72(a0),d0
	btst d0,d7
	jeq Lep_n2
	lea 72(a0),a1
	jsr (a6)
Lep_n2:
	movw 56(a0),d0
	btst d0,d7
	jeq Lep_n3
	lea 56(a0),a1
	jsr (a6)
Lep_n3:
	movw -56(a0),d0
	btst d0,d7
	jeq Lep_n4
	lea -56(a0),a1
	jsr (a6)
Lep_n4:
	movw -72(a0),d0
	btst d0,d7
	jeq Lep_n5
	lea -72(a0),a1
	jsr (a6)
Lep_n5:
	movw -124(a0),d0
	btst d0,d7
	jeq Lep_n6
	lea -124(a0),a1
	jsr (a6)
Lep_n6:
	movw -132(a0),d0
	btst d0,d7
	jeq Lep_n7
	lea -132(a0),a1
	jsr (a6)
Lep_n7:
	dbra d4,Lep_man
	rts
Lep_king:
	movw 4(a0),d0
	btst d0,d7
	jeq Lep_k0
	lea 4(a0),a1
	jsr (a6)
Lep_k0:
	movw -4(a0),d0
	btst d0,d7
	jeq Lep_k1
	lea -4(a0),a1
	jsr (a6)
Lep_k1:
	movw 64(a0),d0
	btst d0,d7
	jeq Lep_k2
	lea 64(a0),a1
	jsr (a6)
Lep_k2:
	movw -64(a0),d0
	btst d0,d7
	jeq Lep_k3
	lea -64(a0),a1
	jsr (a6)
Lep_k3:
	movw 60(a0),d0
	btst d0,d7
	jeq Lep_k4
	lea 60(a0),a1
	jsr (a6)
Lep_k4:
	movw -60(a0),d0
	btst d0,d7
	jeq Lep_k5
	lea -60(a0),a1
	jsr (a6)
Lep_k5:
	movw 68(a0),d0
	btst d0,d7
	jeq Lep_k6
	lea 68(a0),a1
	jsr (a6)
Lep_k6:
	movw -68(a0),d0
	btst d0,d7
	jeq Lep_k7
	lea -68(a0),a1
	jsr (a6)
Lep_k7:
	dbra d4,Lep_man
	rts
| the man at the end of the line in steps of d1
Lep_ray:
	movl a0,a1
Lep_rl:
	addw d1,a1
	tstw (a1)
	jeq Lep_rl
	jmp (a6)
| the most valuable one: d5 its kind; it and everything worth less are not asked for any more
Lep_b:
	moveq #7,d1
	andw d0,d1
	cmpw d1,d6
	jlt Lep_by
	movl d0,-(a7)
	movl a0,a2
	movl a1,d0
	subl a3,d0
	lsrl #2,d0
	movw d3,d1
	movl a4,a1
	jbsr _attacked_68k_r
	movl a2,a0
	movw d0,d1
	movl (a7)+,d0
	tstw d1
	jne Lep_bx
Lep_by:
	moveq #7,d5
	andw d0,d5
	moveq #-2,d1
	lsll d0,d1
	andl d1,d7
	jne Lep_bx
	addql #4,a7
Lep_bx:
	rts
| all of them: bit n of d5 the piece in slot n of our list, bit 16 + n one that is known to be defended
Lep_l:
	moveq #0,d1
	movw 856(a1),d1
	btst d1,d5
	jne Lep_lr
	andw #7,d0
	cmpw d0,d6
	jlt Lep_ly
	addw #16,d1
	btst d1,d5
	jne Lep_lr
	movl d1,-(a7)
	movl a0,a2
	movl a1,d0
	subl a3,d0
	lsrl #2,d0
	movw d3,d1
	movl a4,a1
	jbsr _attacked_68k_r
	movl a2,a0
	movl (a7)+,d1
	tstw d0
	jne Lep_ly
	subw #16,d1
Lep_ly:
	bset d1,d5
Lep_lr:
	rts
