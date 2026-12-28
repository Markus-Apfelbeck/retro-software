| 68020-030 forms (m68k/gen/to68030.py): 0 LEA for ADDA.W #, 0 TST for CMP #0, 0 MOVEQ for a long immediate
| Written by m68k/gen/native000.py (gen_asm68k.py); do not edit.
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
	moveml #0x3f3e,sp@-
	movel sp@(48),a4
	movel sp@(52),d3
	lea Lep_b,a6
	jbsr Lep_men
	addw d5,d5
	lea Lep_value,a0
	moveq #0,d0
	movew a0@(0,d5:l),d0
	moveml sp@+,#0x7cfc
	rts
	.globl _pieces_en_prise_68k
_pieces_en_prise_68k:
	moveml #0x3f3e,sp@-
	movel sp@(48),a4
	movel sp@(52),d3
	lea Lep_l,a6
	jbsr Lep_men
	movel sp@(56),a0
	lea a4@(912),a1
	tstw d3
	jeq Lep_white
	lea a1@(64),a1
Lep_white:
	moveq #0,d0
	tstw d5
	jeq Lep_lx
Lep_ll:
	lsrw #1,d5
	jcc Lep_ln
	movel a1@,a0@+
	addql #1,d0
Lep_ln:
	addql #4,a1
	tstw d5
	jne Lep_ll
Lep_lx:
	moveml sp@+,#0x7cfc
	rts
Lep_value:
	.word 0,0,320,330,500,900,0,0
Lep_men:
	lea a4@(194),a3
	moveq #0,d5
	moveq #0x3c,d7
	moveq #-64,d2
	lea a4@(976),a5
	movew a4@(1046),d4
	tstw d3
	jeq Lep_side
	lslw #8,d7
	moveq #64,d2
	lea a4@(912),a5
	movew a4@(1042),d4
Lep_side:
	subqw #1,d4
Lep_man:
	movel a5@+,d0
	addw d0,d0
	addw d0,d0
	lea a3@(0,d0:l),a0
	movew a0@,d6
	moveq #6,d0
	andw d6,d0
	jeq Lep_pawn
	moveq #7,d0
	andw d0,d6
	movew d6,d0
	subqw #2,d0
	jeq Lep_knight
	subqw #4,d0
	jeq Lep_king
	addqw #2,d0
	jeq Lep_lines
	movew a0@(60),d0
	jne Lep_d0
	movew a0@(120),d0
	jne Lep_d0
	movew a0@(180),d0
	jne Lep_d0
	movew a0@(240),d0
	jne Lep_d0
	movew a0@(300),d0
	jne Lep_d0
	movew a0@(360),d0
	jne Lep_d0
	movew a0@(420),d0
	jne Lep_d0
	jra Lep_d0n
Lep_d0:
	btst d0,d7
	jeq Lep_d0n
	moveq #60,d1
	jbsr Lep_ray
Lep_d0n:
	movew a0@(-60),d0
	jne Lep_d1
	movew a0@(-120),d0
	jne Lep_d1
	movew a0@(-180),d0
	jne Lep_d1
	movew a0@(-240),d0
	jne Lep_d1
	movew a0@(-300),d0
	jne Lep_d1
	movew a0@(-360),d0
	jne Lep_d1
	movew a0@(-420),d0
	jne Lep_d1
	jra Lep_d1n
Lep_d1:
	btst d0,d7
	jeq Lep_d1n
	moveq #-60,d1
	jbsr Lep_ray
Lep_d1n:
	movew a0@(68),d0
	jne Lep_d2
	movew a0@(136),d0
	jne Lep_d2
	movew a0@(204),d0
	jne Lep_d2
	movew a0@(272),d0
	jne Lep_d2
	movew a0@(340),d0
	jne Lep_d2
	movew a0@(408),d0
	jne Lep_d2
	movew a0@(476),d0
	jne Lep_d2
	jra Lep_d2n
Lep_d2:
	btst d0,d7
	jeq Lep_d2n
	moveq #68,d1
	jbsr Lep_ray
Lep_d2n:
	movew a0@(-68),d0
	jne Lep_d3
	movew a0@(-136),d0
	jne Lep_d3
	movew a0@(-204),d0
	jne Lep_d3
	movew a0@(-272),d0
	jne Lep_d3
	movew a0@(-340),d0
	jne Lep_d3
	movew a0@(-408),d0
	jne Lep_d3
	movew a0@(-476),d0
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
	movew a0@(4),d0
	jne Lep_o0
	movew a0@(8),d0
	jne Lep_o0
	movew a0@(12),d0
	jne Lep_o0
	movew a0@(16),d0
	jne Lep_o0
	movew a0@(20),d0
	jne Lep_o0
	movew a0@(24),d0
	jne Lep_o0
	movew a0@(28),d0
	jne Lep_o0
	jra Lep_o0n
Lep_o0:
	btst d0,d7
	jeq Lep_o0n
	moveq #4,d1
	jbsr Lep_ray
Lep_o0n:
	movew a0@(-4),d0
	jne Lep_o1
	movew a0@(-8),d0
	jne Lep_o1
	movew a0@(-12),d0
	jne Lep_o1
	movew a0@(-16),d0
	jne Lep_o1
	movew a0@(-20),d0
	jne Lep_o1
	movew a0@(-24),d0
	jne Lep_o1
	movew a0@(-28),d0
	jne Lep_o1
	jra Lep_o1n
Lep_o1:
	btst d0,d7
	jeq Lep_o1n
	moveq #-4,d1
	jbsr Lep_ray
Lep_o1n:
	movew a0@(64),d0
	jne Lep_o2
	movew a0@(128),d0
	jne Lep_o2
	movew a0@(192),d0
	jne Lep_o2
	movew a0@(256),d0
	jne Lep_o2
	movew a0@(320),d0
	jne Lep_o2
	movew a0@(384),d0
	jne Lep_o2
	movew a0@(448),d0
	jne Lep_o2
	jra Lep_o2n
Lep_o2:
	btst d0,d7
	jeq Lep_o2n
	moveq #64,d1
	jbsr Lep_ray
Lep_o2n:
	movew a0@(-64),d0
	jne Lep_o3
	movew a0@(-128),d0
	jne Lep_o3
	movew a0@(-192),d0
	jne Lep_o3
	movew a0@(-256),d0
	jne Lep_o3
	movew a0@(-320),d0
	jne Lep_o3
	movew a0@(-384),d0
	jne Lep_o3
	movew a0@(-448),d0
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
	movew a0@(-4,d2:w),d0
	btst d0,d7
	jeq Lep_p0
	lea a0@(-4,d2:w),a1
	jsr a6@
Lep_p0:
	movew a0@(4,d2:w),d0
	btst d0,d7
	jeq Lep_p1
	lea a0@(4,d2:w),a1
	jsr a6@
Lep_p1:
	dbra d4,Lep_man
	rts
Lep_knight:
	movew a0@(132),d0
	btst d0,d7
	jeq Lep_n0
	lea a0@(132),a1
	jsr a6@
Lep_n0:
	movew a0@(124),d0
	btst d0,d7
	jeq Lep_n1
	lea a0@(124),a1
	jsr a6@
Lep_n1:
	movew a0@(72),d0
	btst d0,d7
	jeq Lep_n2
	lea a0@(72),a1
	jsr a6@
Lep_n2:
	movew a0@(56),d0
	btst d0,d7
	jeq Lep_n3
	lea a0@(56),a1
	jsr a6@
Lep_n3:
	movew a0@(-56),d0
	btst d0,d7
	jeq Lep_n4
	lea a0@(-56),a1
	jsr a6@
Lep_n4:
	movew a0@(-72),d0
	btst d0,d7
	jeq Lep_n5
	lea a0@(-72),a1
	jsr a6@
Lep_n5:
	movew a0@(-124),d0
	btst d0,d7
	jeq Lep_n6
	lea a0@(-124),a1
	jsr a6@
Lep_n6:
	movew a0@(-132),d0
	btst d0,d7
	jeq Lep_n7
	lea a0@(-132),a1
	jsr a6@
Lep_n7:
	dbra d4,Lep_man
	rts
Lep_king:
	movew a0@(4),d0
	btst d0,d7
	jeq Lep_k0
	lea a0@(4),a1
	jsr a6@
Lep_k0:
	movew a0@(-4),d0
	btst d0,d7
	jeq Lep_k1
	lea a0@(-4),a1
	jsr a6@
Lep_k1:
	movew a0@(64),d0
	btst d0,d7
	jeq Lep_k2
	lea a0@(64),a1
	jsr a6@
Lep_k2:
	movew a0@(-64),d0
	btst d0,d7
	jeq Lep_k3
	lea a0@(-64),a1
	jsr a6@
Lep_k3:
	movew a0@(60),d0
	btst d0,d7
	jeq Lep_k4
	lea a0@(60),a1
	jsr a6@
Lep_k4:
	movew a0@(-60),d0
	btst d0,d7
	jeq Lep_k5
	lea a0@(-60),a1
	jsr a6@
Lep_k5:
	movew a0@(68),d0
	btst d0,d7
	jeq Lep_k6
	lea a0@(68),a1
	jsr a6@
Lep_k6:
	movew a0@(-68),d0
	btst d0,d7
	jeq Lep_k7
	lea a0@(-68),a1
	jsr a6@
Lep_k7:
	dbra d4,Lep_man
	rts
| the man at the end of the line in steps of d1
Lep_ray:
	movel a0,a1
Lep_rl:
	addw d1,a1
	tstw a1@
	jeq Lep_rl
	jmp a6@
| the most valuable one: d5 its kind; it and everything worth less are not asked for any more
Lep_b:
	moveq #7,d1
	andw d0,d1
	cmpw d1,d6
	jlt Lep_by
	movel d0,sp@-
	movel a0,a2
	movel a1,d0
	subl a3,d0
	lsrl #2,d0
	movel d3,sp@-
	movel d0,sp@-
	movel a4,sp@-
	jbsr _attacked_68k
	lea sp@(12),sp
	movel a2,a0
	movew d0,d1
	movel sp@+,d0
	tstw d1
	jne Lep_bx
Lep_by:
	moveq #7,d5
	andw d0,d5
	moveq #-2,d1
	lsll d0,d1
	andl d1,d7
	jne Lep_bx
	addql #4,sp
Lep_bx:
	rts
| all of them: bit n of d5 the piece in slot n of our list, bit 16 + n one that is known to be defended
Lep_l:
	moveq #0,d1
	movew a1@(856),d1
	btst d1,d5
	jne Lep_lr
	andw #7,d0
	cmpw d0,d6
	jlt Lep_ly
	addw #16,d1
	btst d1,d5
	jne Lep_lr
	movel d1,sp@-
	movel a0,a2
	movel a1,d0
	subl a3,d0
	lsrl #2,d0
	movel d3,sp@-
	movel d0,sp@-
	movel a4,sp@-
	jbsr _attacked_68k
	lea sp@(12),sp
	movel a2,a0
	movel sp@+,d1
	tstw d0
	jne Lep_ly
	subw #16,d1
Lep_ly:
	bset d1,d5
Lep_lr:
	rts
