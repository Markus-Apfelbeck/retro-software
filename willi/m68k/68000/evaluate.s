| 68000 form for D-NIX as (m68k/gen/to68000.py from the 68020-040 routine); do not edit.
| evaluate_68k(b): eval.c evaluate_c() for every position but king and pawn
| against king, with no C-only Willi II term on; those go to the C. Written for the 68000 by
| m68k/gen/gen_asm68k.py; do not edit.
| Register entry _evaluate_68k_r (docs/ABI.md): a4 the board, the score back in d0; it
| changes only d0-d3 and a0-a2. d2 mg, d3 eg (White minus Black), a2 the pawn entry;
| a0, a1 the file_nibbles words of White's and Black's pawn files; d0 d1 scratch.
	.text
	.align 1
	.globl _evaluate_68k
| the C entry: d2, d3, a2 and a4 kept for the C caller
_evaluate_68k:
	moveml #<a2,a4,d2,d3>,-(a7)
	movl 20(a7),a4
	jbsr _evaluate_68k_r
	moveml (a7)+,#<a2,a4,d2,d3>
	rts
	.globl _evaluate_68k_r
| the register entry
_evaluate_68k_r:
	tstl _eval_net
	jgt _net_eval_68k_r
	jmi _net_hand_68k_r
	.globl _evaluate_hand_68k_r
_evaluate_hand_68k_r:
	tstl _eval_pawn_endings
	jeq Lev_pe
	tstl 1588(a4)
	jeq Lev_p0
Lev_pe:
	tstl _eval_mobility
	jne Lev_c
	tstl _eval_king_attack
	jne Lev_c
	tstl _eval_piece_terms
	jne Lev_c
	tstb 1615(a4)
	jeq Lev_np
	tstb 1647(a4)
	jeq Lev_np
	movw 1594(a4),d0
	andw _pawn_mask,d0
	mulu #38,d0
	lea _pawn_table,a2
	addl d0,a2
	tstb 18(a2)
	jeq Lev_fill
	movl 1592(a4),d0
	cmpl (a2),d0
	jne Lev_fill
	movl 1596(a4),d0
	cmpl 4(a2),d0
	jne Lev_fill
Lev_hit:
	movl 1580(a4),d2
	addl 8(a2),d2
	movl 1584(a4),d3
	addl 12(a2),d3
Lev_go:
	lea _file_nibbles,a0
	moveq #0,d0
	movb 16(a2),d0
	addw d0,d0
	addw d0,d0
	movl 0(a0,d0),d1
	moveq #0,d0
	movb 17(a2),d0
	addw d0,d0
	addw d0,d0
	movl 0(a0,d0),a1
	movl d1,a0
	movl 1600(a4),d0
	jeq Lev0_r
	movl a0,d1
	notl d1
	andl d1,d0
	jeq Lev0_r
	movl a1,d1
	andl d0,d1
	eorl d1,d0
	jne Lev0_open
Lev0_half:
	tstl d1
	jeq Lev0_r
	movl d1,d0
	swap d0
	addw d0,d1
	movw d1,d0
	lsrw #8,d0
	addw d0,d1
	movw d1,d0
	lsrw #4,d0
	addw d0,d1
	andw #15,d1
	subql #1,d1
Lev0_hl:
	addl _W+124,d2
	addl _W+128,d3
	dbra d1,Lev0_hl
Lev0_r:
	movl 1604(a4),d0
	jeq Lev1_r
	movl a1,d1
	notl d1
	andl d1,d0
	jeq Lev1_r
	movl a0,d1
	andl d0,d1
	eorl d1,d0
	jne Lev1_open
Lev1_half:
	tstl d1
	jeq Lev1_r
	movl d1,d0
	swap d0
	addw d0,d1
	movw d1,d0
	lsrw #8,d0
	addw d0,d1
	movw d1,d0
	lsrw #4,d0
	addw d0,d1
	andw #15,d1
	subql #1,d1
Lev1_hl:
	subl _W+124,d2
	subl _W+128,d3
	dbra d1,Lev1_hl
Lev1_r:
	tstl _eval_bishop_pair
	jeq Lev_sh
	moveq #2,d0
	cmpb 1623(a4),d0
	jgt Lev0_bp
	addl _W+108,d2
	addl _W+112,d3
Lev0_bp:
	moveq #2,d0
	cmpb 1655(a4),d0
	jgt Lev1_bp
	subl _W+108,d2
	subl _W+112,d3
Lev1_bp:
Lev_sh:
	movl 904(a4),d1
	cmpw #8,d1
	jcc Lev0_end
	moveq #-25,d0
	btst d1,d0
	jeq Lev0_end
	movl d1,d0
	addw d0,d0
	addw d0,d0
	lea 0(a4,d0),a0
	tstl d1
	jeq Lev0_f0
	cmpb #1,255(a0)
	jeq Lev0_f0
	cmpb #1,319(a0)
	jne Lev0_f0_n
	subl _W+132,d2
	jra Lev0_f0
Lev0_f0_n:
	subl _W+136,d2
Lev0_f0:
	cmpb #1,259(a0)
	jeq Lev0_f1
	cmpb #1,323(a0)
	jne Lev0_f1_n
	subl _W+132,d2
	jra Lev0_f1
Lev0_f1_n:
	subl _W+136,d2
Lev0_f1:
	cmpw #7,d1
	jeq Lev0_f2
	cmpb #1,263(a0)
	jeq Lev0_f2
	cmpb #1,327(a0)
	jne Lev0_f2_n
	subl _W+132,d2
	jra Lev0_f2
Lev0_f2_n:
	subl _W+136,d2
Lev0_f2:
Lev0_end:
	movl 908(a4),d1
	moveq #112,d0
	subw d0,d1
	cmpw #8,d1
	jcc Lev1_end
	moveq #-25,d0
	btst d1,d0
	jeq Lev1_end
	movl d1,d0
	addw d0,d0
	addw d0,d0
	lea 0(a4,d0),a0
	tstl d1
	jeq Lev1_f0
	cmpb #9,575(a0)
	jeq Lev1_f0
	cmpb #9,511(a0)
	jne Lev1_f0_n
	addl _W+132,d2
	jra Lev1_f0
Lev1_f0_n:
	addl _W+136,d2
Lev1_f0:
	cmpb #9,579(a0)
	jeq Lev1_f1
	cmpb #9,515(a0)
	jne Lev1_f1_n
	addl _W+132,d2
	jra Lev1_f1
Lev1_f1_n:
	addl _W+136,d2
Lev1_f1:
	cmpw #7,d1
	jeq Lev1_f2
	cmpb #9,583(a0)
	jeq Lev1_f2
	cmpb #9,519(a0)
	jne Lev1_f2_n
	addl _W+132,d2
	jra Lev1_f2
Lev1_f2_n:
	addl _W+136,d2
Lev1_f2:
Lev1_end:
Lev_ps:
	tstl _eval_passer_kings
	jne Lev_pk
Lev_pkr:
	movw d2,d0
	extl d0
	cmpl d2,d0
	jne Lev_c
	movw d3,d0
	extl d0
	cmpl d3,d0
	jne Lev_c
	movl 1588(a4),d0
	moveq #24,d1
	cmpl d1,d0
	jge Lev_mg
	subl d0,d1
	muls d0,d2
	muls d1,d3
	addl d3,d2
	divs #24,d2
	jvs Lev_c
	extl d2
Lev_mg:
	tstb 899(a4)
	jeq Lev_white
	negl d2
Lev_white:
	addl _W+148,d2
	movl d2,d0
	rts
Lev_fill:
	movl a2,-(a7)
	movl a4,-(a7)
	jbsr _eval_pawn_fill
	addql #8,a7
	jra Lev_hit
Lev0_open:
	movl d1,-(a7)
	movl d0,d1
	swap d1
	addw d1,d0
	movw d0,d1
	lsrw #8,d1
	addw d1,d0
	movw d0,d1
	lsrw #4,d1
	addw d1,d0
	andw #15,d0
	subql #1,d0
Lev0_ol:
	addl _W+116,d2
	addl _W+120,d3
	dbra d0,Lev0_ol
	movl (a7)+,d1
	jra Lev0_half
Lev1_open:
	movl d1,-(a7)
	movl d0,d1
	swap d1
	addw d1,d0
	movw d0,d1
	lsrw #8,d1
	addw d1,d0
	movw d0,d1
	lsrw #4,d1
	addw d1,d0
	andw #15,d0
	subql #1,d0
Lev1_ol:
	subl _W+116,d2
	subl _W+120,d3
	dbra d0,Lev1_ol
	movl (a7)+,d1
	jra Lev1_half
Lev_pk:
	moveml #<d4,d5,d6>,-(a7)
	lea _king_dist,a1
	moveq #0,d4
	movb 19(a2),d4
	jeq Lev_pk0_end
	lea 21(a2),a0
	subql #1,d4
Lev_pk0_loop:
	moveq #0,d0
	movb (a0)+,d0
	addl #16,d0
	movl d0,d1
	lsrw #4,d1
	subqw #3,d1
	jle Lev_pk0_next
	movl 908(a4),d5
	subl d0,d5
	moveq #0,d6
	movb 119(a1,d5),d6
	addl d6,d6
	movl 904(a4),d5
	subl d0,d5
	moveq #0,d0
	movb 119(a1,d5),d0
	subl d0,d6
	asll d1,d6
	addl d6,d3
Lev_pk0_next:
	dbra d4,Lev_pk0_loop
Lev_pk0_end:
	moveq #0,d4
	movb 20(a2),d4
	jeq Lev_pk1_end
	lea 29(a2),a0
	subql #1,d4
Lev_pk1_loop:
	moveq #0,d0
	movb (a0)+,d0
	addl #-16,d0
	movl d0,d1
	lsrw #4,d1
	negw d1
	addqw #7,d1
	subqw #3,d1
	jle Lev_pk1_next
	movl 904(a4),d5
	subl d0,d5
	moveq #0,d6
	movb 119(a1,d5),d6
	addl d6,d6
	movl 908(a4),d5
	subl d0,d5
	moveq #0,d0
	movb 119(a1,d5),d0
	subl d0,d6
	asll d1,d6
	subl d6,d3
Lev_pk1_next:
	dbra d4,Lev_pk1_loop
Lev_pk1_end:
	moveml (a7)+,#<d4,d5,d6>
	jra Lev_pkr
Lev_np:
	tstl 1588(a4)
	jeq Lev_c
	jbsr Lev_entry
	lea _mop_material+160,a0
	moveq #0,d1
	moveq #0,d0
	movb 1619(a4),d0
	subb 1651(a4),d0
	jeq Lev_mk2
	extw d0
	extl d0
	addl d0,d0
	addw -128(a0,d0),d1
Lev_mk2:
	moveq #0,d0
	movb 1623(a4),d0
	subb 1655(a4),d0
	jeq Lev_mk3
	extw d0
	extl d0
	addl d0,d0
	addw -64(a0,d0),d1
Lev_mk3:
	moveq #0,d0
	movb 1627(a4),d0
	subb 1659(a4),d0
	jeq Lev_mk4
	extw d0
	extl d0
	addl d0,d0
	addw 0(a0,d0),d1
Lev_mk4:
	moveq #0,d0
	movb 1631(a4),d0
	subb 1663(a4),d0
	jeq Lev_mk5
	extw d0
	extl d0
	addl d0,d0
	addw 64(a0,d0),d1
Lev_mk5:
	extl d1
	cmpl _W+16,d1
	jlt Lev_mop1
	tstb 1647(a4)
	jne Lev_go
	lea _mop_edge,a0
	movl 908(a4),d0
	addl d0,d0
	movw 0(a0,d0),d1
	extl d1
	addl d1,d3
	movl 908(a4),d0
	subl 904(a4),d0
	lea _mop_kings+238,a0
	addl d0,d0
	movw 0(a0,d0),d1
	extl d1
	addl d1,d3
	jra Lev_go
Lev_mop1:
	negl d1
	cmpl _W+16,d1
	jlt Lev_go
	tstb 1615(a4)
	jne Lev_go
	lea _mop_edge,a0
	movl 904(a4),d0
	addl d0,d0
	movw 0(a0,d0),d1
	extl d1
	subl d1,d3
	movl 904(a4),d0
	subl 908(a4),d0
	lea _mop_kings+238,a0
	addl d0,d0
	movw 0(a0,d0),d1
	extl d1
	subl d1,d3
	jra Lev_go
Lev_p0:
	tstl _eval_mobility
	jne Lev_c
	tstl _eval_king_attack
	jne Lev_c
	tstl _eval_piece_terms
	jne Lev_c
	movb 1043(a4),d0
	addb 1047(a4),d0
	cmpb #3,d0
	jeq Lev_c
	jbsr Lev_entry
	movl 1612(a4),d0
	subl 1644(a4),d0
	asll #6,d0
	addl d0,d3
	lea _king_dist,a1
	moveq #0,d2
	movb 19(a2),d2
	jeq Lev_sq0_end
	lea 21(a2),a0
	subql #1,d2
Lev_sq0_loop:
	moveq #0,d1
	movb (a0)+,d1
	moveq #7,d0
	andl d1,d0
	lsrw #4,d1
	addl #112,d0
	subqw #7,d1
	negw d1
	cmpw #4,d1
	jgt Lev_sq0_next
	subl 908(a4),d0
	movb 119(a1,d0),d0
	extw d0
	subw d1,d0
	cmpb #0,899(a4)
	jeq Lev_sq0_own
	subqw #1,d0
Lev_sq0_own:
	tstw d0
	jle Lev_sq0_next
	addl #512,d3
Lev_sq0_next:
	dbra d2,Lev_sq0_loop
Lev_sq0_end:
	moveq #0,d2
	movb 20(a2),d2
	jeq Lev_sq1_end
	lea 29(a2),a0
	subql #1,d2
Lev_sq1_loop:
	moveq #0,d1
	movb (a0)+,d1
	moveq #7,d0
	andl d1,d0
	lsrw #4,d1
	cmpw #4,d1
	jgt Lev_sq1_next
	subl 904(a4),d0
	movb 119(a1,d0),d0
	extw d0
	subw d1,d0
	cmpb #1,899(a4)
	jeq Lev_sq1_own
	subqw #1,d0
Lev_sq1_own:
	tstw d0
	jle Lev_sq1_next
	subl #512,d3
Lev_sq1_next:
	dbra d2,Lev_sq1_loop
Lev_sq1_end:
	moveq #0,d2
	jra Lev_ps
Lev_entry:
	movw 1594(a4),d0
	andw _pawn_mask,d0
	mulu #38,d0
	lea _pawn_table,a2
	addl d0,a2
	tstb 18(a2)
	jeq Lev_efill
	movl 1592(a4),d0
	cmpl (a2),d0
	jne Lev_efill
	movl 1596(a4),d0
	cmpl 4(a2),d0
	jeq Lev_ehit
Lev_efill:
	movl a2,-(a7)
	movl a4,-(a7)
	jbsr _eval_pawn_fill
	addql #8,a7
Lev_ehit:
	movl 1580(a4),d2
	addl 8(a2),d2
	movl 1584(a4),d3
	addl 12(a2),d3
	rts
Lev_c:
	movl a4,-(a7)
	jbsr _evaluate_hand_c
	addql #4,a7
	rts
