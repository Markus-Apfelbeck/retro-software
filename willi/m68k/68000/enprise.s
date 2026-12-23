| Written for the 68000 by m68k/gen/native000.py (gen_asm68k.py); do not edit.
| en_prise_68k(b, s): see.c en_prise_c(), the same answer; a pawn or a king goes to the C.
| The enemy is looked at first, in rising order of value: one worth less than the piece answers 1. Our
| defenders matter only where another enemy attacks, so they are asked for (attacked_68k) only then; a pawn
| that defends a knight or a bishop ends the search early.
| a0 the low word of the cell of s, a1 the board, d1 the kind of the piece, d2 an attacker was seen.
	.text
	.align 1
	.globl _en_prise_68k
_en_prise_68k:
	movl 4(a7),a1
	movl 8(a7),d0
	addw d0,d0
	addw d0,d0
	lea 0(a1,d0),a0
	lea 194(a0),a0
	movw (a0),d1
	moveq #7,d0
	andw d1,d0
	subqw #2,d0
	cmpw #3,d0
	jhi _en_prise_c
	movl d2,-(a7)
	moveq #0,d2
	btst #3,d1
	jne Lep_b
Lep_w:
	moveq #9,d0
	cmpb 61(a0),d0
	jeq Lep_w_y1
	cmpb 69(a0),d0
	jeq Lep_w_y1
	cmpw #2,d1
	jne Lep_w_np
	moveq #1,d0
	cmpb -59(a0),d0
	jeq Lep_w_n1
	cmpb -67(a0),d0
	jeq Lep_w_n1
Lep_w_np:
	tstb 1651(a1)
	jeq Lep_w_nn
	moveq #10,d0
	cmpb 133(a0),d0
	jeq Lep_w_n
	cmpb 125(a0),d0
	jeq Lep_w_n
	cmpb 73(a0),d0
	jeq Lep_w_n
	cmpb 57(a0),d0
	jeq Lep_w_n
	cmpb -55(a0),d0
	jeq Lep_w_n
	cmpb -71(a0),d0
	jeq Lep_w_n
	cmpb -123(a0),d0
	jeq Lep_w_n
	cmpb -131(a0),d0
	jeq Lep_w_n
	jra Lep_w_nn
Lep_w_n1:
	moveq #0,d0
	movl (a7)+,d2
	tstl d0
	rts
Lep_w_n:
	cmpw #2,d1
	jne Lep_w_y1
	moveq #1,d2
	jra Lep_w_nn
Lep_w_y1:
	moveq #1,d0
	movl (a7)+,d2
	rts
Lep_w_nn:
	cmpw #3,d1
	jne Lep_w_nb
	moveq #1,d0
	cmpb -59(a0),d0
	jeq Lep_w_n1
	cmpb -67(a0),d0
	jeq Lep_w_n1
Lep_w_nb:
	movb 1655(a1),d0
	orb 1663(a1),d0
	jeq Lep_w_dx
	movw 60(a0),d0
	jne Lep_w_d0
	movw 120(a0),d0
	jne Lep_w_d0
	movw 180(a0),d0
	jne Lep_w_d0
	movw 240(a0),d0
	jne Lep_w_d0
	movw 300(a0),d0
	jne Lep_w_d0
	movw 360(a0),d0
	jne Lep_w_d0
	movw 420(a0),d0
	jne Lep_w_d0
	jra Lep_w_d0n
Lep_w_d0:
	subw #11,d0
	jeq Lep_w_d0k
	subqw #2,d0
	jne Lep_w_d0n
	moveq #1,d2
	jra Lep_w_d0n
Lep_w_d0k:
	moveq #1,d2
	cmpw #3,d1
	jhi Lep_w_y1
Lep_w_d0n:
	movw -60(a0),d0
	jne Lep_w_d1
	movw -120(a0),d0
	jne Lep_w_d1
	movw -180(a0),d0
	jne Lep_w_d1
	movw -240(a0),d0
	jne Lep_w_d1
	movw -300(a0),d0
	jne Lep_w_d1
	movw -360(a0),d0
	jne Lep_w_d1
	movw -420(a0),d0
	jne Lep_w_d1
	jra Lep_w_d1n
Lep_w_d1:
	subw #11,d0
	jeq Lep_w_d1k
	subqw #2,d0
	jne Lep_w_d1n
	moveq #1,d2
	jra Lep_w_d1n
Lep_w_d1k:
	moveq #1,d2
	cmpw #3,d1
	jhi Lep_w_y1
Lep_w_d1n:
	movw 68(a0),d0
	jne Lep_w_d2
	movw 136(a0),d0
	jne Lep_w_d2
	movw 204(a0),d0
	jne Lep_w_d2
	movw 272(a0),d0
	jne Lep_w_d2
	movw 340(a0),d0
	jne Lep_w_d2
	movw 408(a0),d0
	jne Lep_w_d2
	movw 476(a0),d0
	jne Lep_w_d2
	jra Lep_w_d2n
Lep_w_d2:
	subw #11,d0
	jeq Lep_w_d2k
	subqw #2,d0
	jne Lep_w_d2n
	moveq #1,d2
	jra Lep_w_d2n
Lep_w_d2k:
	moveq #1,d2
	cmpw #3,d1
	jhi Lep_w_y1
Lep_w_d2n:
	movw -68(a0),d0
	jne Lep_w_d3
	movw -136(a0),d0
	jne Lep_w_d3
	movw -204(a0),d0
	jne Lep_w_d3
	movw -272(a0),d0
	jne Lep_w_d3
	movw -340(a0),d0
	jne Lep_w_d3
	movw -408(a0),d0
	jne Lep_w_d3
	movw -476(a0),d0
	jne Lep_w_d3
	jra Lep_w_d3n
Lep_w_d3:
	subw #11,d0
	jeq Lep_w_d3k
	subqw #2,d0
	jne Lep_w_d3n
	moveq #1,d2
	jra Lep_w_d3n
Lep_w_d3k:
	moveq #1,d2
	cmpw #3,d1
	jhi Lep_w_y1
Lep_w_d3n:
Lep_w_dx:
	movb 1659(a1),d0
	orb 1663(a1),d0
	jeq Lep_w_ox
	movw 4(a0),d0
	jne Lep_w_o0
	movw 8(a0),d0
	jne Lep_w_o0
	movw 12(a0),d0
	jne Lep_w_o0
	movw 16(a0),d0
	jne Lep_w_o0
	movw 20(a0),d0
	jne Lep_w_o0
	movw 24(a0),d0
	jne Lep_w_o0
	movw 28(a0),d0
	jne Lep_w_o0
	jra Lep_w_o0n
Lep_w_o0:
	subw #12,d0
	jeq Lep_w_o0k
	subqw #1,d0
	jne Lep_w_o0n
	moveq #1,d2
	jra Lep_w_o0n
Lep_w_o0k:
	moveq #1,d2
	cmpw #4,d1
	jhi Lep_w_y1
Lep_w_o0n:
	movw -4(a0),d0
	jne Lep_w_o1
	movw -8(a0),d0
	jne Lep_w_o1
	movw -12(a0),d0
	jne Lep_w_o1
	movw -16(a0),d0
	jne Lep_w_o1
	movw -20(a0),d0
	jne Lep_w_o1
	movw -24(a0),d0
	jne Lep_w_o1
	movw -28(a0),d0
	jne Lep_w_o1
	jra Lep_w_o1n
Lep_w_o1:
	subw #12,d0
	jeq Lep_w_o1k
	subqw #1,d0
	jne Lep_w_o1n
	moveq #1,d2
	jra Lep_w_o1n
Lep_w_o1k:
	moveq #1,d2
	cmpw #4,d1
	jhi Lep_w_y1
Lep_w_o1n:
	movw 64(a0),d0
	jne Lep_w_o2
	movw 128(a0),d0
	jne Lep_w_o2
	movw 192(a0),d0
	jne Lep_w_o2
	movw 256(a0),d0
	jne Lep_w_o2
	movw 320(a0),d0
	jne Lep_w_o2
	movw 384(a0),d0
	jne Lep_w_o2
	movw 448(a0),d0
	jne Lep_w_o2
	jra Lep_w_o2n
Lep_w_o2:
	subw #12,d0
	jeq Lep_w_o2k
	subqw #1,d0
	jne Lep_w_o2n
	moveq #1,d2
	jra Lep_w_o2n
Lep_w_o2k:
	moveq #1,d2
	cmpw #4,d1
	jhi Lep_w_y1
Lep_w_o2n:
	movw -64(a0),d0
	jne Lep_w_o3
	movw -128(a0),d0
	jne Lep_w_o3
	movw -192(a0),d0
	jne Lep_w_o3
	movw -256(a0),d0
	jne Lep_w_o3
	movw -320(a0),d0
	jne Lep_w_o3
	movw -384(a0),d0
	jne Lep_w_o3
	movw -448(a0),d0
	jne Lep_w_o3
	jra Lep_w_o3n
Lep_w_o3:
	subw #12,d0
	jeq Lep_w_o3k
	subqw #1,d0
	jne Lep_w_o3n
	moveq #1,d2
	jra Lep_w_o3n
Lep_w_o3k:
	moveq #1,d2
	cmpw #4,d1
	jhi Lep_w_y1
Lep_w_o3n:
Lep_w_ox:
	tstw d2
	jne Lep_w_own
	movl a1,-(a7)
	movl 908(a1),d0
	addw d0,d0
	addw d0,d0
	lea 0(a1,d0),a1
	lea 194(a1),a1
	movl a1,d0
	subl a0,d0
	jpl Lep_w_kp
	negl d0
Lep_w_kp:
	cmpw #68,d0
	jhi Lep_w_none
	jeq Lep_w_ky
	subqw #4,d0
	jeq Lep_w_ky
	subw #56,d0
	jeq Lep_w_ky
	subqw #4,d0
	jne Lep_w_none
Lep_w_ky:
	tstw (a1)
	jeq Lep_w_none
	movl (a7)+,a1
Lep_w_own:
	movl a0,d0
	subl a1,d0
	subw #194,d0
	lsrw #2,d0
	moveq #0,d1
	movl (a7)+,d2
	jbsr _attacked_68k_r
	eorw #1,d0
	rts
Lep_w_none:
	addql #4,a7
	movl (a7)+,d2
	moveq #0,d0
	rts
Lep_b:
	subqw #8,d1
	moveq #1,d0
	cmpb -59(a0),d0
	jeq Lep_b_y1
	cmpb -67(a0),d0
	jeq Lep_b_y1
	cmpw #2,d1
	jne Lep_b_np
	moveq #9,d0
	cmpb 61(a0),d0
	jeq Lep_b_n1
	cmpb 69(a0),d0
	jeq Lep_b_n1
Lep_b_np:
	tstb 1619(a1)
	jeq Lep_b_nn
	moveq #2,d0
	cmpb 133(a0),d0
	jeq Lep_b_n
	cmpb 125(a0),d0
	jeq Lep_b_n
	cmpb 73(a0),d0
	jeq Lep_b_n
	cmpb 57(a0),d0
	jeq Lep_b_n
	cmpb -55(a0),d0
	jeq Lep_b_n
	cmpb -71(a0),d0
	jeq Lep_b_n
	cmpb -123(a0),d0
	jeq Lep_b_n
	cmpb -131(a0),d0
	jeq Lep_b_n
	jra Lep_b_nn
Lep_b_n1:
	moveq #0,d0
	movl (a7)+,d2
	tstl d0
	rts
Lep_b_n:
	cmpw #2,d1
	jne Lep_b_y1
	moveq #1,d2
	jra Lep_b_nn
Lep_b_y1:
	moveq #1,d0
	movl (a7)+,d2
	rts
Lep_b_nn:
	cmpw #3,d1
	jne Lep_b_nb
	moveq #9,d0
	cmpb 61(a0),d0
	jeq Lep_b_n1
	cmpb 69(a0),d0
	jeq Lep_b_n1
Lep_b_nb:
	movb 1623(a1),d0
	orb 1631(a1),d0
	jeq Lep_b_dx
	movw 60(a0),d0
	jne Lep_b_d0
	movw 120(a0),d0
	jne Lep_b_d0
	movw 180(a0),d0
	jne Lep_b_d0
	movw 240(a0),d0
	jne Lep_b_d0
	movw 300(a0),d0
	jne Lep_b_d0
	movw 360(a0),d0
	jne Lep_b_d0
	movw 420(a0),d0
	jne Lep_b_d0
	jra Lep_b_d0n
Lep_b_d0:
	subqw #3,d0
	jeq Lep_b_d0k
	subqw #2,d0
	jne Lep_b_d0n
	moveq #1,d2
	jra Lep_b_d0n
Lep_b_d0k:
	moveq #1,d2
	cmpw #3,d1
	jhi Lep_b_y1
Lep_b_d0n:
	movw -60(a0),d0
	jne Lep_b_d1
	movw -120(a0),d0
	jne Lep_b_d1
	movw -180(a0),d0
	jne Lep_b_d1
	movw -240(a0),d0
	jne Lep_b_d1
	movw -300(a0),d0
	jne Lep_b_d1
	movw -360(a0),d0
	jne Lep_b_d1
	movw -420(a0),d0
	jne Lep_b_d1
	jra Lep_b_d1n
Lep_b_d1:
	subqw #3,d0
	jeq Lep_b_d1k
	subqw #2,d0
	jne Lep_b_d1n
	moveq #1,d2
	jra Lep_b_d1n
Lep_b_d1k:
	moveq #1,d2
	cmpw #3,d1
	jhi Lep_b_y1
Lep_b_d1n:
	movw 68(a0),d0
	jne Lep_b_d2
	movw 136(a0),d0
	jne Lep_b_d2
	movw 204(a0),d0
	jne Lep_b_d2
	movw 272(a0),d0
	jne Lep_b_d2
	movw 340(a0),d0
	jne Lep_b_d2
	movw 408(a0),d0
	jne Lep_b_d2
	movw 476(a0),d0
	jne Lep_b_d2
	jra Lep_b_d2n
Lep_b_d2:
	subqw #3,d0
	jeq Lep_b_d2k
	subqw #2,d0
	jne Lep_b_d2n
	moveq #1,d2
	jra Lep_b_d2n
Lep_b_d2k:
	moveq #1,d2
	cmpw #3,d1
	jhi Lep_b_y1
Lep_b_d2n:
	movw -68(a0),d0
	jne Lep_b_d3
	movw -136(a0),d0
	jne Lep_b_d3
	movw -204(a0),d0
	jne Lep_b_d3
	movw -272(a0),d0
	jne Lep_b_d3
	movw -340(a0),d0
	jne Lep_b_d3
	movw -408(a0),d0
	jne Lep_b_d3
	movw -476(a0),d0
	jne Lep_b_d3
	jra Lep_b_d3n
Lep_b_d3:
	subqw #3,d0
	jeq Lep_b_d3k
	subqw #2,d0
	jne Lep_b_d3n
	moveq #1,d2
	jra Lep_b_d3n
Lep_b_d3k:
	moveq #1,d2
	cmpw #3,d1
	jhi Lep_b_y1
Lep_b_d3n:
Lep_b_dx:
	movb 1627(a1),d0
	orb 1631(a1),d0
	jeq Lep_b_ox
	movw 4(a0),d0
	jne Lep_b_o0
	movw 8(a0),d0
	jne Lep_b_o0
	movw 12(a0),d0
	jne Lep_b_o0
	movw 16(a0),d0
	jne Lep_b_o0
	movw 20(a0),d0
	jne Lep_b_o0
	movw 24(a0),d0
	jne Lep_b_o0
	movw 28(a0),d0
	jne Lep_b_o0
	jra Lep_b_o0n
Lep_b_o0:
	subqw #4,d0
	jeq Lep_b_o0k
	subqw #1,d0
	jne Lep_b_o0n
	moveq #1,d2
	jra Lep_b_o0n
Lep_b_o0k:
	moveq #1,d2
	cmpw #4,d1
	jhi Lep_b_y1
Lep_b_o0n:
	movw -4(a0),d0
	jne Lep_b_o1
	movw -8(a0),d0
	jne Lep_b_o1
	movw -12(a0),d0
	jne Lep_b_o1
	movw -16(a0),d0
	jne Lep_b_o1
	movw -20(a0),d0
	jne Lep_b_o1
	movw -24(a0),d0
	jne Lep_b_o1
	movw -28(a0),d0
	jne Lep_b_o1
	jra Lep_b_o1n
Lep_b_o1:
	subqw #4,d0
	jeq Lep_b_o1k
	subqw #1,d0
	jne Lep_b_o1n
	moveq #1,d2
	jra Lep_b_o1n
Lep_b_o1k:
	moveq #1,d2
	cmpw #4,d1
	jhi Lep_b_y1
Lep_b_o1n:
	movw 64(a0),d0
	jne Lep_b_o2
	movw 128(a0),d0
	jne Lep_b_o2
	movw 192(a0),d0
	jne Lep_b_o2
	movw 256(a0),d0
	jne Lep_b_o2
	movw 320(a0),d0
	jne Lep_b_o2
	movw 384(a0),d0
	jne Lep_b_o2
	movw 448(a0),d0
	jne Lep_b_o2
	jra Lep_b_o2n
Lep_b_o2:
	subqw #4,d0
	jeq Lep_b_o2k
	subqw #1,d0
	jne Lep_b_o2n
	moveq #1,d2
	jra Lep_b_o2n
Lep_b_o2k:
	moveq #1,d2
	cmpw #4,d1
	jhi Lep_b_y1
Lep_b_o2n:
	movw -64(a0),d0
	jne Lep_b_o3
	movw -128(a0),d0
	jne Lep_b_o3
	movw -192(a0),d0
	jne Lep_b_o3
	movw -256(a0),d0
	jne Lep_b_o3
	movw -320(a0),d0
	jne Lep_b_o3
	movw -384(a0),d0
	jne Lep_b_o3
	movw -448(a0),d0
	jne Lep_b_o3
	jra Lep_b_o3n
Lep_b_o3:
	subqw #4,d0
	jeq Lep_b_o3k
	subqw #1,d0
	jne Lep_b_o3n
	moveq #1,d2
	jra Lep_b_o3n
Lep_b_o3k:
	moveq #1,d2
	cmpw #4,d1
	jhi Lep_b_y1
Lep_b_o3n:
Lep_b_ox:
	tstw d2
	jne Lep_b_own
	movl a1,-(a7)
	movl 904(a1),d0
	addw d0,d0
	addw d0,d0
	lea 0(a1,d0),a1
	lea 194(a1),a1
	movl a1,d0
	subl a0,d0
	jpl Lep_b_kp
	negl d0
Lep_b_kp:
	cmpw #68,d0
	jhi Lep_b_none
	jeq Lep_b_ky
	subqw #4,d0
	jeq Lep_b_ky
	subw #56,d0
	jeq Lep_b_ky
	subqw #4,d0
	jne Lep_b_none
Lep_b_ky:
	tstw (a1)
	jeq Lep_b_none
	movl (a7)+,a1
Lep_b_own:
	movl a0,d0
	subl a1,d0
	subw #194,d0
	lsrw #2,d0
	moveq #1,d1
	movl (a7)+,d2
	jbsr _attacked_68k_r
	eorw #1,d0
	rts
Lep_b_none:
	addql #4,a7
	movl (a7)+,d2
	moveq #0,d0
	rts
