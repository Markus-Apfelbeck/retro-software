| Written for the 68000 by m68k/gen/native000.py (gen_asm68k.py); do not edit.
| see_ge_scan_68k(b, m, t): see.c see_ge_scan_c(), the same answer for every board, move and bound.
| Two things are done otherwise than in the C, with the same answer:
|   - the bound that ends the scan is asked before the next attacker is looked for, not after: no
|     recapture gains more than the piece it takes, so a bound above that piece settles the
|     exchange whether there is a recapture or not (the C finds the attacker first);
|   - the rays are not remembered: most exchanges end after one or two looks.
| Register entry _see_ge_68k_r: a4 the board, a3 its squares, d0 the move, d1 the bound t; the answer
| in d0; d0-d3, a0-a2 changed. _see_go_68k_r: the same for a plain capture with d2 = victim - t >= 0,
| d3 = the value of the capturing piece > d2, a1 and a2 the low words of the cells of to and from.
| Two loops, one for each side to move; a turn of a loop is two looks. In the first (the side
| recaptured from) the exchange holds if the gain of the recapture is at most d2, d3 being the piece on
| the square; in the second it holds if the gain is at least d3, d2 being the piece. The lifted
| pieces are on the stack (cell, then piece), a 0 under them.
	.text
	.align 1
	.globl _see_ge_scan_68k
	.globl _see_ge_68k_r
	.globl _see_go_68k_r
_see_ge_scan_68k:
	moveml #<a2,a3,a4,d2,d3>,-(a7)
	movl 24(a7),a4
	movl 28(a7),d0
	movl 32(a7),d1
	lea 192(a4),a3
	jbsr _see_ge_68k_r
	moveml (a7)+,#<a2,a3,a4,d2,d3>
	rts
_see_ge_68k_r:
	moveq #0,d2
	movw d0,d2
	andw #0x3f80,d2
	lsrw #5,d2
	lea 2(a3,d2),a1
	moveq #127,d3
	andw d0,d3
	addw d3,d3
	addw d3,d3
	lea 2(a3,d3),a2
	lea Lsg_val,a0
	movl d0,d2
	andl #376832,d2
	jne Lsg_special
	moveq #0,d3
	movb 1(a1),d3
	addw d3,d3
	movw 0(a0,d3),d2
	moveq #0,d3
	movb 1(a2),d3
	addw d3,d3
	movw 0(a0,d3),d3
	subw d1,d2
	jlt Lsg_no0
	cmpw d2,d3
	jle Lsg_yes0
_see_go_68k_r:
	moveq #0,d1
	movl d1,-(a7)
	movw (a2),-(a7)
	movl a2,-(a7)
	movw d1,(a2)
Lsg_side:
	tstb 899(a4)
	jne Lsg_b_u
Lsg_w_u:
	moveq #9,d0
	cmpb 61(a1),d0
	jeq Lsg_w_u_p0
	cmpb 69(a1),d0
	jeq Lsg_w_u_p1
	tstb 1651(a4)
	jeq Lsg_w_u_nn
	addqw #1,d0
	cmpb 133(a1),d0
	jeq Lsg_w_u_n0
	cmpb 125(a1),d0
	jeq Lsg_w_u_n1
	cmpb 73(a1),d0
	jeq Lsg_w_u_n2
	cmpb 57(a1),d0
	jeq Lsg_w_u_n3
	cmpb -55(a1),d0
	jeq Lsg_w_u_n4
	cmpb -71(a1),d0
	jeq Lsg_w_u_n5
	cmpb -123(a1),d0
	jeq Lsg_w_u_n6
	cmpb -131(a1),d0
	jeq Lsg_w_u_n7
Lsg_w_u_nn:
	subl a0,a0
	movb 1655(a4),d0
	orb 1663(a4),d0
	jeq Lsg_w_u_dx
	movl #0x2800,d1
	movw 60(a1),d0
	jne Lsg_w_u_d0
	movw 120(a1),d0
	jne Lsg_w_u_d0
	movw 180(a1),d0
	jne Lsg_w_u_d0
	movw 240(a1),d0
	jne Lsg_w_u_d0
	movw 300(a1),d0
	jne Lsg_w_u_d0
	movw 360(a1),d0
	jne Lsg_w_u_d0
	movw 420(a1),d0
	jne Lsg_w_u_d0
	jra Lsg_w_u_d0n
Lsg_w_u_d0q:
	movl a0,d0
	jne Lsg_w_u_d0n
	movw #60,a0
	jra Lsg_w_u_d0n
Lsg_w_u_d0:
	btst d0,d1
	jeq Lsg_w_u_d0n
	cmpw #13,d0
	jeq Lsg_w_u_d0q
	jra Lsg_w_u_d0f
Lsg_w_u_d0n:
	movw -60(a1),d0
	jne Lsg_w_u_d1
	movw -120(a1),d0
	jne Lsg_w_u_d1
	movw -180(a1),d0
	jne Lsg_w_u_d1
	movw -240(a1),d0
	jne Lsg_w_u_d1
	movw -300(a1),d0
	jne Lsg_w_u_d1
	movw -360(a1),d0
	jne Lsg_w_u_d1
	movw -420(a1),d0
	jne Lsg_w_u_d1
	jra Lsg_w_u_d1n
Lsg_w_u_d1q:
	movl a0,d0
	jne Lsg_w_u_d1n
	movw #-60,a0
	jra Lsg_w_u_d1n
Lsg_w_u_d1:
	btst d0,d1
	jeq Lsg_w_u_d1n
	cmpw #13,d0
	jeq Lsg_w_u_d1q
	jra Lsg_w_u_d1f
Lsg_w_u_d1n:
	movw 68(a1),d0
	jne Lsg_w_u_d2
	movw 136(a1),d0
	jne Lsg_w_u_d2
	movw 204(a1),d0
	jne Lsg_w_u_d2
	movw 272(a1),d0
	jne Lsg_w_u_d2
	movw 340(a1),d0
	jne Lsg_w_u_d2
	movw 408(a1),d0
	jne Lsg_w_u_d2
	movw 476(a1),d0
	jne Lsg_w_u_d2
	jra Lsg_w_u_d2n
Lsg_w_u_d2q:
	movl a0,d0
	jne Lsg_w_u_d2n
	movw #68,a0
	jra Lsg_w_u_d2n
Lsg_w_u_d2:
	btst d0,d1
	jeq Lsg_w_u_d2n
	cmpw #13,d0
	jeq Lsg_w_u_d2q
	jra Lsg_w_u_d2f
Lsg_w_u_d2n:
	movw -68(a1),d0
	jne Lsg_w_u_d3
	movw -136(a1),d0
	jne Lsg_w_u_d3
	movw -204(a1),d0
	jne Lsg_w_u_d3
	movw -272(a1),d0
	jne Lsg_w_u_d3
	movw -340(a1),d0
	jne Lsg_w_u_d3
	movw -408(a1),d0
	jne Lsg_w_u_d3
	movw -476(a1),d0
	jne Lsg_w_u_d3
	jra Lsg_w_u_d3n
Lsg_w_u_d3q:
	movl a0,d0
	jne Lsg_w_u_d3n
	movw #-68,a0
	jra Lsg_w_u_d3n
Lsg_w_u_d3:
	btst d0,d1
	jeq Lsg_w_u_d3n
	cmpw #13,d0
	jeq Lsg_w_u_d3q
	jra Lsg_w_u_d3f
Lsg_w_u_d3n:
Lsg_w_u_dx:
	movb 1659(a4),d0
	orb 1663(a4),d0
	jeq Lsg_w_u_ox
	subl a2,a2
	movl #0x3000,d1
	movw 4(a1),d0
	jne Lsg_w_u_o0
	movw 8(a1),d0
	jne Lsg_w_u_o0
	movw 12(a1),d0
	jne Lsg_w_u_o0
	movw 16(a1),d0
	jne Lsg_w_u_o0
	movw 20(a1),d0
	jne Lsg_w_u_o0
	movw 24(a1),d0
	jne Lsg_w_u_o0
	movw 28(a1),d0
	jne Lsg_w_u_o0
	jra Lsg_w_u_o0n
Lsg_w_u_o0q:
	movl a2,d0
	jne Lsg_w_u_o0n
	movw #4,a2
	jra Lsg_w_u_o0n
Lsg_w_u_o0:
	btst d0,d1
	jeq Lsg_w_u_o0n
	cmpw #13,d0
	jeq Lsg_w_u_o0q
	jra Lsg_w_u_o0f
Lsg_w_u_o0n:
	movw -4(a1),d0
	jne Lsg_w_u_o1
	movw -8(a1),d0
	jne Lsg_w_u_o1
	movw -12(a1),d0
	jne Lsg_w_u_o1
	movw -16(a1),d0
	jne Lsg_w_u_o1
	movw -20(a1),d0
	jne Lsg_w_u_o1
	movw -24(a1),d0
	jne Lsg_w_u_o1
	movw -28(a1),d0
	jne Lsg_w_u_o1
	jra Lsg_w_u_o1n
Lsg_w_u_o1q:
	movl a2,d0
	jne Lsg_w_u_o1n
	movw #-4,a2
	jra Lsg_w_u_o1n
Lsg_w_u_o1:
	btst d0,d1
	jeq Lsg_w_u_o1n
	cmpw #13,d0
	jeq Lsg_w_u_o1q
	jra Lsg_w_u_o1f
Lsg_w_u_o1n:
	movw 64(a1),d0
	jne Lsg_w_u_o2
	movw 128(a1),d0
	jne Lsg_w_u_o2
	movw 192(a1),d0
	jne Lsg_w_u_o2
	movw 256(a1),d0
	jne Lsg_w_u_o2
	movw 320(a1),d0
	jne Lsg_w_u_o2
	movw 384(a1),d0
	jne Lsg_w_u_o2
	movw 448(a1),d0
	jne Lsg_w_u_o2
	jra Lsg_w_u_o2n
Lsg_w_u_o2q:
	movl a2,d0
	jne Lsg_w_u_o2n
	movw #64,a2
	jra Lsg_w_u_o2n
Lsg_w_u_o2:
	btst d0,d1
	jeq Lsg_w_u_o2n
	cmpw #13,d0
	jeq Lsg_w_u_o2q
	jra Lsg_w_u_o2f
Lsg_w_u_o2n:
	movw -64(a1),d0
	jne Lsg_w_u_o3
	movw -128(a1),d0
	jne Lsg_w_u_o3
	movw -192(a1),d0
	jne Lsg_w_u_o3
	movw -256(a1),d0
	jne Lsg_w_u_o3
	movw -320(a1),d0
	jne Lsg_w_u_o3
	movw -384(a1),d0
	jne Lsg_w_u_o3
	movw -448(a1),d0
	jne Lsg_w_u_o3
	jra Lsg_w_u_o3n
Lsg_w_u_o3q:
	movl a2,d0
	jne Lsg_w_u_o3n
	movw #-64,a2
	jra Lsg_w_u_o3n
Lsg_w_u_o3:
	btst d0,d1
	jeq Lsg_w_u_o3n
	cmpw #13,d0
	jeq Lsg_w_u_o3q
	jra Lsg_w_u_o3f
Lsg_w_u_o3n:
	movl a2,d1
	jne Lsg_w_u_q
	movl a0,d1
	jne Lsg_w_u_q
Lsg_w_u_ox:
	movl 908(a4),d0
	addw d0,d0
	addw d0,d0
	lea 2(a3,d0),a2
	movl a2,d0
	subl a1,d0
	jpl Lsg_w_u_kp
	negl d0
Lsg_w_u_kp:
	subqw #4,d0
	jeq Lsg_w_u_k
	subw #56,d0
	jeq Lsg_w_u_k
	subqw #4,d0
	jeq Lsg_w_u_k
	subqw #4,d0
	jne Lsg_yes
Lsg_w_u_k:
	tstw (a2)
	jeq Lsg_yes
	clrw (a2)
	movl a1,d0
	subl a3,d0
	lsrl #2,d0
	moveq #0,d1
	movl a4,a1
	jbsr _attacked_68k_r
	movw #14,(a2)
	tstl d0
	jne Lsg_yes
	jra Lsg_no
Lsg_w_u_d0f:
	moveq #60,d1
	jra Lsg_w_u_b
Lsg_w_u_d1f:
	moveq #-60,d1
	jra Lsg_w_u_b
Lsg_w_u_d2f:
	moveq #68,d1
	jra Lsg_w_u_b
Lsg_w_u_d3f:
	moveq #-68,d1
Lsg_w_u_b:
	subw d2,d3
	movw #330,d2
	cmpw d3,d2
	jlt Lsg_no
	jra Lsg_w_u_walk
Lsg_w_u_o0f:
	moveq #4,d1
	jra Lsg_w_u_r
Lsg_w_u_o1f:
	moveq #-4,d1
	jra Lsg_w_u_r
Lsg_w_u_o2f:
	moveq #64,d1
	jra Lsg_w_u_r
Lsg_w_u_o3f:
	moveq #-64,d1
Lsg_w_u_r:
	subw d2,d3
	movw #500,d2
	cmpw d3,d2
	jlt Lsg_no
	jra Lsg_w_u_walk
Lsg_w_u_q:
	subw d2,d3
	movw #900,d2
	cmpw d3,d2
	jlt Lsg_no
Lsg_w_u_walk:
	movl a1,a2
Lsg_w_u_w:
	addl d1,a2
	tstw (a2)
	jeq Lsg_w_u_w
	jra Lsg_w_u_lift
Lsg_w_u_n0:
	lea 132(a1),a2
	jra Lsg_w_u_n
Lsg_w_u_n1:
	lea 124(a1),a2
	jra Lsg_w_u_n
Lsg_w_u_n2:
	lea 72(a1),a2
	jra Lsg_w_u_n
Lsg_w_u_n3:
	lea 56(a1),a2
	jra Lsg_w_u_n
Lsg_w_u_n4:
	lea -56(a1),a2
	jra Lsg_w_u_n
Lsg_w_u_n5:
	lea -72(a1),a2
	jra Lsg_w_u_n
Lsg_w_u_n6:
	lea -124(a1),a2
	jra Lsg_w_u_n
Lsg_w_u_n7:
	lea -132(a1),a2
Lsg_w_u_n:
	subw d2,d3
	movw #320,d2
	cmpw d3,d2
	jlt Lsg_no
	jra Lsg_w_u_lift
Lsg_w_u_p0:
	lea 60(a1),a2
	jra Lsg_w_u_p
Lsg_w_u_p1:
	lea 68(a1),a2
Lsg_w_u_p:
	subw d2,d3
	movw #100,d2
	cmpw d3,d2
	jlt Lsg_no
Lsg_w_u_lift:
	movw (a2),-(a7)
	movl a2,-(a7)
	clrw (a2)
Lsg_w_l:
	moveq #1,d0
	cmpb -59(a1),d0
	jeq Lsg_w_l_p0
	cmpb -67(a1),d0
	jeq Lsg_w_l_p1
	tstb 1619(a4)
	jeq Lsg_w_l_nn
	addqw #1,d0
	cmpb 133(a1),d0
	jeq Lsg_w_l_n0
	cmpb 125(a1),d0
	jeq Lsg_w_l_n1
	cmpb 73(a1),d0
	jeq Lsg_w_l_n2
	cmpb 57(a1),d0
	jeq Lsg_w_l_n3
	cmpb -55(a1),d0
	jeq Lsg_w_l_n4
	cmpb -71(a1),d0
	jeq Lsg_w_l_n5
	cmpb -123(a1),d0
	jeq Lsg_w_l_n6
	cmpb -131(a1),d0
	jeq Lsg_w_l_n7
Lsg_w_l_nn:
	subl a0,a0
	movb 1623(a4),d0
	orb 1631(a4),d0
	jeq Lsg_w_l_dx
	moveq #0x28,d1
	movw 60(a1),d0
	jne Lsg_w_l_d0
	movw 120(a1),d0
	jne Lsg_w_l_d0
	movw 180(a1),d0
	jne Lsg_w_l_d0
	movw 240(a1),d0
	jne Lsg_w_l_d0
	movw 300(a1),d0
	jne Lsg_w_l_d0
	movw 360(a1),d0
	jne Lsg_w_l_d0
	movw 420(a1),d0
	jne Lsg_w_l_d0
	jra Lsg_w_l_d0n
Lsg_w_l_d0q:
	movl a0,d0
	jne Lsg_w_l_d0n
	movw #60,a0
	jra Lsg_w_l_d0n
Lsg_w_l_d0:
	btst d0,d1
	jeq Lsg_w_l_d0n
	cmpw #5,d0
	jeq Lsg_w_l_d0q
	jra Lsg_w_l_d0f
Lsg_w_l_d0n:
	movw -60(a1),d0
	jne Lsg_w_l_d1
	movw -120(a1),d0
	jne Lsg_w_l_d1
	movw -180(a1),d0
	jne Lsg_w_l_d1
	movw -240(a1),d0
	jne Lsg_w_l_d1
	movw -300(a1),d0
	jne Lsg_w_l_d1
	movw -360(a1),d0
	jne Lsg_w_l_d1
	movw -420(a1),d0
	jne Lsg_w_l_d1
	jra Lsg_w_l_d1n
Lsg_w_l_d1q:
	movl a0,d0
	jne Lsg_w_l_d1n
	movw #-60,a0
	jra Lsg_w_l_d1n
Lsg_w_l_d1:
	btst d0,d1
	jeq Lsg_w_l_d1n
	cmpw #5,d0
	jeq Lsg_w_l_d1q
	jra Lsg_w_l_d1f
Lsg_w_l_d1n:
	movw 68(a1),d0
	jne Lsg_w_l_d2
	movw 136(a1),d0
	jne Lsg_w_l_d2
	movw 204(a1),d0
	jne Lsg_w_l_d2
	movw 272(a1),d0
	jne Lsg_w_l_d2
	movw 340(a1),d0
	jne Lsg_w_l_d2
	movw 408(a1),d0
	jne Lsg_w_l_d2
	movw 476(a1),d0
	jne Lsg_w_l_d2
	jra Lsg_w_l_d2n
Lsg_w_l_d2q:
	movl a0,d0
	jne Lsg_w_l_d2n
	movw #68,a0
	jra Lsg_w_l_d2n
Lsg_w_l_d2:
	btst d0,d1
	jeq Lsg_w_l_d2n
	cmpw #5,d0
	jeq Lsg_w_l_d2q
	jra Lsg_w_l_d2f
Lsg_w_l_d2n:
	movw -68(a1),d0
	jne Lsg_w_l_d3
	movw -136(a1),d0
	jne Lsg_w_l_d3
	movw -204(a1),d0
	jne Lsg_w_l_d3
	movw -272(a1),d0
	jne Lsg_w_l_d3
	movw -340(a1),d0
	jne Lsg_w_l_d3
	movw -408(a1),d0
	jne Lsg_w_l_d3
	movw -476(a1),d0
	jne Lsg_w_l_d3
	jra Lsg_w_l_d3n
Lsg_w_l_d3q:
	movl a0,d0
	jne Lsg_w_l_d3n
	movw #-68,a0
	jra Lsg_w_l_d3n
Lsg_w_l_d3:
	btst d0,d1
	jeq Lsg_w_l_d3n
	cmpw #5,d0
	jeq Lsg_w_l_d3q
	jra Lsg_w_l_d3f
Lsg_w_l_d3n:
Lsg_w_l_dx:
	movb 1627(a4),d0
	orb 1631(a4),d0
	jeq Lsg_w_l_ox
	subl a2,a2
	moveq #0x30,d1
	movw 4(a1),d0
	jne Lsg_w_l_o0
	movw 8(a1),d0
	jne Lsg_w_l_o0
	movw 12(a1),d0
	jne Lsg_w_l_o0
	movw 16(a1),d0
	jne Lsg_w_l_o0
	movw 20(a1),d0
	jne Lsg_w_l_o0
	movw 24(a1),d0
	jne Lsg_w_l_o0
	movw 28(a1),d0
	jne Lsg_w_l_o0
	jra Lsg_w_l_o0n
Lsg_w_l_o0q:
	movl a2,d0
	jne Lsg_w_l_o0n
	movw #4,a2
	jra Lsg_w_l_o0n
Lsg_w_l_o0:
	btst d0,d1
	jeq Lsg_w_l_o0n
	cmpw #5,d0
	jeq Lsg_w_l_o0q
	jra Lsg_w_l_o0f
Lsg_w_l_o0n:
	movw -4(a1),d0
	jne Lsg_w_l_o1
	movw -8(a1),d0
	jne Lsg_w_l_o1
	movw -12(a1),d0
	jne Lsg_w_l_o1
	movw -16(a1),d0
	jne Lsg_w_l_o1
	movw -20(a1),d0
	jne Lsg_w_l_o1
	movw -24(a1),d0
	jne Lsg_w_l_o1
	movw -28(a1),d0
	jne Lsg_w_l_o1
	jra Lsg_w_l_o1n
Lsg_w_l_o1q:
	movl a2,d0
	jne Lsg_w_l_o1n
	movw #-4,a2
	jra Lsg_w_l_o1n
Lsg_w_l_o1:
	btst d0,d1
	jeq Lsg_w_l_o1n
	cmpw #5,d0
	jeq Lsg_w_l_o1q
	jra Lsg_w_l_o1f
Lsg_w_l_o1n:
	movw 64(a1),d0
	jne Lsg_w_l_o2
	movw 128(a1),d0
	jne Lsg_w_l_o2
	movw 192(a1),d0
	jne Lsg_w_l_o2
	movw 256(a1),d0
	jne Lsg_w_l_o2
	movw 320(a1),d0
	jne Lsg_w_l_o2
	movw 384(a1),d0
	jne Lsg_w_l_o2
	movw 448(a1),d0
	jne Lsg_w_l_o2
	jra Lsg_w_l_o2n
Lsg_w_l_o2q:
	movl a2,d0
	jne Lsg_w_l_o2n
	movw #64,a2
	jra Lsg_w_l_o2n
Lsg_w_l_o2:
	btst d0,d1
	jeq Lsg_w_l_o2n
	cmpw #5,d0
	jeq Lsg_w_l_o2q
	jra Lsg_w_l_o2f
Lsg_w_l_o2n:
	movw -64(a1),d0
	jne Lsg_w_l_o3
	movw -128(a1),d0
	jne Lsg_w_l_o3
	movw -192(a1),d0
	jne Lsg_w_l_o3
	movw -256(a1),d0
	jne Lsg_w_l_o3
	movw -320(a1),d0
	jne Lsg_w_l_o3
	movw -384(a1),d0
	jne Lsg_w_l_o3
	movw -448(a1),d0
	jne Lsg_w_l_o3
	jra Lsg_w_l_o3n
Lsg_w_l_o3q:
	movl a2,d0
	jne Lsg_w_l_o3n
	movw #-64,a2
	jra Lsg_w_l_o3n
Lsg_w_l_o3:
	btst d0,d1
	jeq Lsg_w_l_o3n
	cmpw #5,d0
	jeq Lsg_w_l_o3q
	jra Lsg_w_l_o3f
Lsg_w_l_o3n:
	movl a2,d1
	jne Lsg_w_l_q
	movl a0,d1
	jne Lsg_w_l_q
Lsg_w_l_ox:
	movl 904(a4),d0
	addw d0,d0
	addw d0,d0
	lea 2(a3,d0),a2
	movl a2,d0
	subl a1,d0
	jpl Lsg_w_l_kp
	negl d0
Lsg_w_l_kp:
	subqw #4,d0
	jeq Lsg_w_l_k
	subw #56,d0
	jeq Lsg_w_l_k
	subqw #4,d0
	jeq Lsg_w_l_k
	subqw #4,d0
	jne Lsg_no
Lsg_w_l_k:
	tstw (a2)
	jeq Lsg_no
	clrw (a2)
	movl a1,d0
	subl a3,d0
	lsrl #2,d0
	moveq #1,d1
	movl a4,a1
	jbsr _attacked_68k_r
	movw #6,(a2)
	tstl d0
	jne Lsg_no
	jra Lsg_yes
Lsg_w_l_d0f:
	moveq #60,d1
	jra Lsg_w_l_b
Lsg_w_l_d1f:
	moveq #-60,d1
	jra Lsg_w_l_b
Lsg_w_l_d2f:
	moveq #68,d1
	jra Lsg_w_l_b
Lsg_w_l_d3f:
	moveq #-68,d1
Lsg_w_l_b:
	subw d3,d2
	movw #330,d3
	cmpw d2,d3
	jle Lsg_yes
	jra Lsg_w_l_walk
Lsg_w_l_o0f:
	moveq #4,d1
	jra Lsg_w_l_r
Lsg_w_l_o1f:
	moveq #-4,d1
	jra Lsg_w_l_r
Lsg_w_l_o2f:
	moveq #64,d1
	jra Lsg_w_l_r
Lsg_w_l_o3f:
	moveq #-64,d1
Lsg_w_l_r:
	subw d3,d2
	movw #500,d3
	cmpw d2,d3
	jle Lsg_yes
	jra Lsg_w_l_walk
Lsg_w_l_q:
	subw d3,d2
	movw #900,d3
	cmpw d2,d3
	jle Lsg_yes
Lsg_w_l_walk:
	movl a1,a2
Lsg_w_l_w:
	addl d1,a2
	tstw (a2)
	jeq Lsg_w_l_w
	jra Lsg_w_l_lift
Lsg_w_l_n0:
	lea 132(a1),a2
	jra Lsg_w_l_n
Lsg_w_l_n1:
	lea 124(a1),a2
	jra Lsg_w_l_n
Lsg_w_l_n2:
	lea 72(a1),a2
	jra Lsg_w_l_n
Lsg_w_l_n3:
	lea 56(a1),a2
	jra Lsg_w_l_n
Lsg_w_l_n4:
	lea -56(a1),a2
	jra Lsg_w_l_n
Lsg_w_l_n5:
	lea -72(a1),a2
	jra Lsg_w_l_n
Lsg_w_l_n6:
	lea -124(a1),a2
	jra Lsg_w_l_n
Lsg_w_l_n7:
	lea -132(a1),a2
Lsg_w_l_n:
	subw d3,d2
	movw #320,d3
	cmpw d2,d3
	jle Lsg_yes
	jra Lsg_w_l_lift
Lsg_w_l_p0:
	lea -60(a1),a2
	jra Lsg_w_l_p
Lsg_w_l_p1:
	lea -68(a1),a2
Lsg_w_l_p:
	subw d3,d2
	movw #100,d3
	cmpw d2,d3
	jle Lsg_yes
Lsg_w_l_lift:
	movw (a2),-(a7)
	movl a2,-(a7)
	clrw (a2)
	jra Lsg_w_u
Lsg_b_u:
	moveq #1,d0
	cmpb -59(a1),d0
	jeq Lsg_b_u_p0
	cmpb -67(a1),d0
	jeq Lsg_b_u_p1
	tstb 1619(a4)
	jeq Lsg_b_u_nn
	addqw #1,d0
	cmpb 133(a1),d0
	jeq Lsg_b_u_n0
	cmpb 125(a1),d0
	jeq Lsg_b_u_n1
	cmpb 73(a1),d0
	jeq Lsg_b_u_n2
	cmpb 57(a1),d0
	jeq Lsg_b_u_n3
	cmpb -55(a1),d0
	jeq Lsg_b_u_n4
	cmpb -71(a1),d0
	jeq Lsg_b_u_n5
	cmpb -123(a1),d0
	jeq Lsg_b_u_n6
	cmpb -131(a1),d0
	jeq Lsg_b_u_n7
Lsg_b_u_nn:
	subl a0,a0
	movb 1623(a4),d0
	orb 1631(a4),d0
	jeq Lsg_b_u_dx
	moveq #0x28,d1
	movw 60(a1),d0
	jne Lsg_b_u_d0
	movw 120(a1),d0
	jne Lsg_b_u_d0
	movw 180(a1),d0
	jne Lsg_b_u_d0
	movw 240(a1),d0
	jne Lsg_b_u_d0
	movw 300(a1),d0
	jne Lsg_b_u_d0
	movw 360(a1),d0
	jne Lsg_b_u_d0
	movw 420(a1),d0
	jne Lsg_b_u_d0
	jra Lsg_b_u_d0n
Lsg_b_u_d0q:
	movl a0,d0
	jne Lsg_b_u_d0n
	movw #60,a0
	jra Lsg_b_u_d0n
Lsg_b_u_d0:
	btst d0,d1
	jeq Lsg_b_u_d0n
	cmpw #5,d0
	jeq Lsg_b_u_d0q
	jra Lsg_b_u_d0f
Lsg_b_u_d0n:
	movw -60(a1),d0
	jne Lsg_b_u_d1
	movw -120(a1),d0
	jne Lsg_b_u_d1
	movw -180(a1),d0
	jne Lsg_b_u_d1
	movw -240(a1),d0
	jne Lsg_b_u_d1
	movw -300(a1),d0
	jne Lsg_b_u_d1
	movw -360(a1),d0
	jne Lsg_b_u_d1
	movw -420(a1),d0
	jne Lsg_b_u_d1
	jra Lsg_b_u_d1n
Lsg_b_u_d1q:
	movl a0,d0
	jne Lsg_b_u_d1n
	movw #-60,a0
	jra Lsg_b_u_d1n
Lsg_b_u_d1:
	btst d0,d1
	jeq Lsg_b_u_d1n
	cmpw #5,d0
	jeq Lsg_b_u_d1q
	jra Lsg_b_u_d1f
Lsg_b_u_d1n:
	movw 68(a1),d0
	jne Lsg_b_u_d2
	movw 136(a1),d0
	jne Lsg_b_u_d2
	movw 204(a1),d0
	jne Lsg_b_u_d2
	movw 272(a1),d0
	jne Lsg_b_u_d2
	movw 340(a1),d0
	jne Lsg_b_u_d2
	movw 408(a1),d0
	jne Lsg_b_u_d2
	movw 476(a1),d0
	jne Lsg_b_u_d2
	jra Lsg_b_u_d2n
Lsg_b_u_d2q:
	movl a0,d0
	jne Lsg_b_u_d2n
	movw #68,a0
	jra Lsg_b_u_d2n
Lsg_b_u_d2:
	btst d0,d1
	jeq Lsg_b_u_d2n
	cmpw #5,d0
	jeq Lsg_b_u_d2q
	jra Lsg_b_u_d2f
Lsg_b_u_d2n:
	movw -68(a1),d0
	jne Lsg_b_u_d3
	movw -136(a1),d0
	jne Lsg_b_u_d3
	movw -204(a1),d0
	jne Lsg_b_u_d3
	movw -272(a1),d0
	jne Lsg_b_u_d3
	movw -340(a1),d0
	jne Lsg_b_u_d3
	movw -408(a1),d0
	jne Lsg_b_u_d3
	movw -476(a1),d0
	jne Lsg_b_u_d3
	jra Lsg_b_u_d3n
Lsg_b_u_d3q:
	movl a0,d0
	jne Lsg_b_u_d3n
	movw #-68,a0
	jra Lsg_b_u_d3n
Lsg_b_u_d3:
	btst d0,d1
	jeq Lsg_b_u_d3n
	cmpw #5,d0
	jeq Lsg_b_u_d3q
	jra Lsg_b_u_d3f
Lsg_b_u_d3n:
Lsg_b_u_dx:
	movb 1627(a4),d0
	orb 1631(a4),d0
	jeq Lsg_b_u_ox
	subl a2,a2
	moveq #0x30,d1
	movw 4(a1),d0
	jne Lsg_b_u_o0
	movw 8(a1),d0
	jne Lsg_b_u_o0
	movw 12(a1),d0
	jne Lsg_b_u_o0
	movw 16(a1),d0
	jne Lsg_b_u_o0
	movw 20(a1),d0
	jne Lsg_b_u_o0
	movw 24(a1),d0
	jne Lsg_b_u_o0
	movw 28(a1),d0
	jne Lsg_b_u_o0
	jra Lsg_b_u_o0n
Lsg_b_u_o0q:
	movl a2,d0
	jne Lsg_b_u_o0n
	movw #4,a2
	jra Lsg_b_u_o0n
Lsg_b_u_o0:
	btst d0,d1
	jeq Lsg_b_u_o0n
	cmpw #5,d0
	jeq Lsg_b_u_o0q
	jra Lsg_b_u_o0f
Lsg_b_u_o0n:
	movw -4(a1),d0
	jne Lsg_b_u_o1
	movw -8(a1),d0
	jne Lsg_b_u_o1
	movw -12(a1),d0
	jne Lsg_b_u_o1
	movw -16(a1),d0
	jne Lsg_b_u_o1
	movw -20(a1),d0
	jne Lsg_b_u_o1
	movw -24(a1),d0
	jne Lsg_b_u_o1
	movw -28(a1),d0
	jne Lsg_b_u_o1
	jra Lsg_b_u_o1n
Lsg_b_u_o1q:
	movl a2,d0
	jne Lsg_b_u_o1n
	movw #-4,a2
	jra Lsg_b_u_o1n
Lsg_b_u_o1:
	btst d0,d1
	jeq Lsg_b_u_o1n
	cmpw #5,d0
	jeq Lsg_b_u_o1q
	jra Lsg_b_u_o1f
Lsg_b_u_o1n:
	movw 64(a1),d0
	jne Lsg_b_u_o2
	movw 128(a1),d0
	jne Lsg_b_u_o2
	movw 192(a1),d0
	jne Lsg_b_u_o2
	movw 256(a1),d0
	jne Lsg_b_u_o2
	movw 320(a1),d0
	jne Lsg_b_u_o2
	movw 384(a1),d0
	jne Lsg_b_u_o2
	movw 448(a1),d0
	jne Lsg_b_u_o2
	jra Lsg_b_u_o2n
Lsg_b_u_o2q:
	movl a2,d0
	jne Lsg_b_u_o2n
	movw #64,a2
	jra Lsg_b_u_o2n
Lsg_b_u_o2:
	btst d0,d1
	jeq Lsg_b_u_o2n
	cmpw #5,d0
	jeq Lsg_b_u_o2q
	jra Lsg_b_u_o2f
Lsg_b_u_o2n:
	movw -64(a1),d0
	jne Lsg_b_u_o3
	movw -128(a1),d0
	jne Lsg_b_u_o3
	movw -192(a1),d0
	jne Lsg_b_u_o3
	movw -256(a1),d0
	jne Lsg_b_u_o3
	movw -320(a1),d0
	jne Lsg_b_u_o3
	movw -384(a1),d0
	jne Lsg_b_u_o3
	movw -448(a1),d0
	jne Lsg_b_u_o3
	jra Lsg_b_u_o3n
Lsg_b_u_o3q:
	movl a2,d0
	jne Lsg_b_u_o3n
	movw #-64,a2
	jra Lsg_b_u_o3n
Lsg_b_u_o3:
	btst d0,d1
	jeq Lsg_b_u_o3n
	cmpw #5,d0
	jeq Lsg_b_u_o3q
	jra Lsg_b_u_o3f
Lsg_b_u_o3n:
	movl a2,d1
	jne Lsg_b_u_q
	movl a0,d1
	jne Lsg_b_u_q
Lsg_b_u_ox:
	movl 904(a4),d0
	addw d0,d0
	addw d0,d0
	lea 2(a3,d0),a2
	movl a2,d0
	subl a1,d0
	jpl Lsg_b_u_kp
	negl d0
Lsg_b_u_kp:
	subqw #4,d0
	jeq Lsg_b_u_k
	subw #56,d0
	jeq Lsg_b_u_k
	subqw #4,d0
	jeq Lsg_b_u_k
	subqw #4,d0
	jne Lsg_yes
Lsg_b_u_k:
	tstw (a2)
	jeq Lsg_yes
	clrw (a2)
	movl a1,d0
	subl a3,d0
	lsrl #2,d0
	moveq #1,d1
	movl a4,a1
	jbsr _attacked_68k_r
	movw #6,(a2)
	tstl d0
	jne Lsg_yes
	jra Lsg_no
Lsg_b_u_d0f:
	moveq #60,d1
	jra Lsg_b_u_b
Lsg_b_u_d1f:
	moveq #-60,d1
	jra Lsg_b_u_b
Lsg_b_u_d2f:
	moveq #68,d1
	jra Lsg_b_u_b
Lsg_b_u_d3f:
	moveq #-68,d1
Lsg_b_u_b:
	subw d2,d3
	movw #330,d2
	cmpw d3,d2
	jlt Lsg_no
	jra Lsg_b_u_walk
Lsg_b_u_o0f:
	moveq #4,d1
	jra Lsg_b_u_r
Lsg_b_u_o1f:
	moveq #-4,d1
	jra Lsg_b_u_r
Lsg_b_u_o2f:
	moveq #64,d1
	jra Lsg_b_u_r
Lsg_b_u_o3f:
	moveq #-64,d1
Lsg_b_u_r:
	subw d2,d3
	movw #500,d2
	cmpw d3,d2
	jlt Lsg_no
	jra Lsg_b_u_walk
Lsg_b_u_q:
	subw d2,d3
	movw #900,d2
	cmpw d3,d2
	jlt Lsg_no
Lsg_b_u_walk:
	movl a1,a2
Lsg_b_u_w:
	addl d1,a2
	tstw (a2)
	jeq Lsg_b_u_w
	jra Lsg_b_u_lift
Lsg_b_u_n0:
	lea 132(a1),a2
	jra Lsg_b_u_n
Lsg_b_u_n1:
	lea 124(a1),a2
	jra Lsg_b_u_n
Lsg_b_u_n2:
	lea 72(a1),a2
	jra Lsg_b_u_n
Lsg_b_u_n3:
	lea 56(a1),a2
	jra Lsg_b_u_n
Lsg_b_u_n4:
	lea -56(a1),a2
	jra Lsg_b_u_n
Lsg_b_u_n5:
	lea -72(a1),a2
	jra Lsg_b_u_n
Lsg_b_u_n6:
	lea -124(a1),a2
	jra Lsg_b_u_n
Lsg_b_u_n7:
	lea -132(a1),a2
Lsg_b_u_n:
	subw d2,d3
	movw #320,d2
	cmpw d3,d2
	jlt Lsg_no
	jra Lsg_b_u_lift
Lsg_b_u_p0:
	lea -60(a1),a2
	jra Lsg_b_u_p
Lsg_b_u_p1:
	lea -68(a1),a2
Lsg_b_u_p:
	subw d2,d3
	movw #100,d2
	cmpw d3,d2
	jlt Lsg_no
Lsg_b_u_lift:
	movw (a2),-(a7)
	movl a2,-(a7)
	clrw (a2)
Lsg_b_l:
	moveq #9,d0
	cmpb 61(a1),d0
	jeq Lsg_b_l_p0
	cmpb 69(a1),d0
	jeq Lsg_b_l_p1
	tstb 1651(a4)
	jeq Lsg_b_l_nn
	addqw #1,d0
	cmpb 133(a1),d0
	jeq Lsg_b_l_n0
	cmpb 125(a1),d0
	jeq Lsg_b_l_n1
	cmpb 73(a1),d0
	jeq Lsg_b_l_n2
	cmpb 57(a1),d0
	jeq Lsg_b_l_n3
	cmpb -55(a1),d0
	jeq Lsg_b_l_n4
	cmpb -71(a1),d0
	jeq Lsg_b_l_n5
	cmpb -123(a1),d0
	jeq Lsg_b_l_n6
	cmpb -131(a1),d0
	jeq Lsg_b_l_n7
Lsg_b_l_nn:
	subl a0,a0
	movb 1655(a4),d0
	orb 1663(a4),d0
	jeq Lsg_b_l_dx
	movl #0x2800,d1
	movw 60(a1),d0
	jne Lsg_b_l_d0
	movw 120(a1),d0
	jne Lsg_b_l_d0
	movw 180(a1),d0
	jne Lsg_b_l_d0
	movw 240(a1),d0
	jne Lsg_b_l_d0
	movw 300(a1),d0
	jne Lsg_b_l_d0
	movw 360(a1),d0
	jne Lsg_b_l_d0
	movw 420(a1),d0
	jne Lsg_b_l_d0
	jra Lsg_b_l_d0n
Lsg_b_l_d0q:
	movl a0,d0
	jne Lsg_b_l_d0n
	movw #60,a0
	jra Lsg_b_l_d0n
Lsg_b_l_d0:
	btst d0,d1
	jeq Lsg_b_l_d0n
	cmpw #13,d0
	jeq Lsg_b_l_d0q
	jra Lsg_b_l_d0f
Lsg_b_l_d0n:
	movw -60(a1),d0
	jne Lsg_b_l_d1
	movw -120(a1),d0
	jne Lsg_b_l_d1
	movw -180(a1),d0
	jne Lsg_b_l_d1
	movw -240(a1),d0
	jne Lsg_b_l_d1
	movw -300(a1),d0
	jne Lsg_b_l_d1
	movw -360(a1),d0
	jne Lsg_b_l_d1
	movw -420(a1),d0
	jne Lsg_b_l_d1
	jra Lsg_b_l_d1n
Lsg_b_l_d1q:
	movl a0,d0
	jne Lsg_b_l_d1n
	movw #-60,a0
	jra Lsg_b_l_d1n
Lsg_b_l_d1:
	btst d0,d1
	jeq Lsg_b_l_d1n
	cmpw #13,d0
	jeq Lsg_b_l_d1q
	jra Lsg_b_l_d1f
Lsg_b_l_d1n:
	movw 68(a1),d0
	jne Lsg_b_l_d2
	movw 136(a1),d0
	jne Lsg_b_l_d2
	movw 204(a1),d0
	jne Lsg_b_l_d2
	movw 272(a1),d0
	jne Lsg_b_l_d2
	movw 340(a1),d0
	jne Lsg_b_l_d2
	movw 408(a1),d0
	jne Lsg_b_l_d2
	movw 476(a1),d0
	jne Lsg_b_l_d2
	jra Lsg_b_l_d2n
Lsg_b_l_d2q:
	movl a0,d0
	jne Lsg_b_l_d2n
	movw #68,a0
	jra Lsg_b_l_d2n
Lsg_b_l_d2:
	btst d0,d1
	jeq Lsg_b_l_d2n
	cmpw #13,d0
	jeq Lsg_b_l_d2q
	jra Lsg_b_l_d2f
Lsg_b_l_d2n:
	movw -68(a1),d0
	jne Lsg_b_l_d3
	movw -136(a1),d0
	jne Lsg_b_l_d3
	movw -204(a1),d0
	jne Lsg_b_l_d3
	movw -272(a1),d0
	jne Lsg_b_l_d3
	movw -340(a1),d0
	jne Lsg_b_l_d3
	movw -408(a1),d0
	jne Lsg_b_l_d3
	movw -476(a1),d0
	jne Lsg_b_l_d3
	jra Lsg_b_l_d3n
Lsg_b_l_d3q:
	movl a0,d0
	jne Lsg_b_l_d3n
	movw #-68,a0
	jra Lsg_b_l_d3n
Lsg_b_l_d3:
	btst d0,d1
	jeq Lsg_b_l_d3n
	cmpw #13,d0
	jeq Lsg_b_l_d3q
	jra Lsg_b_l_d3f
Lsg_b_l_d3n:
Lsg_b_l_dx:
	movb 1659(a4),d0
	orb 1663(a4),d0
	jeq Lsg_b_l_ox
	subl a2,a2
	movl #0x3000,d1
	movw 4(a1),d0
	jne Lsg_b_l_o0
	movw 8(a1),d0
	jne Lsg_b_l_o0
	movw 12(a1),d0
	jne Lsg_b_l_o0
	movw 16(a1),d0
	jne Lsg_b_l_o0
	movw 20(a1),d0
	jne Lsg_b_l_o0
	movw 24(a1),d0
	jne Lsg_b_l_o0
	movw 28(a1),d0
	jne Lsg_b_l_o0
	jra Lsg_b_l_o0n
Lsg_b_l_o0q:
	movl a2,d0
	jne Lsg_b_l_o0n
	movw #4,a2
	jra Lsg_b_l_o0n
Lsg_b_l_o0:
	btst d0,d1
	jeq Lsg_b_l_o0n
	cmpw #13,d0
	jeq Lsg_b_l_o0q
	jra Lsg_b_l_o0f
Lsg_b_l_o0n:
	movw -4(a1),d0
	jne Lsg_b_l_o1
	movw -8(a1),d0
	jne Lsg_b_l_o1
	movw -12(a1),d0
	jne Lsg_b_l_o1
	movw -16(a1),d0
	jne Lsg_b_l_o1
	movw -20(a1),d0
	jne Lsg_b_l_o1
	movw -24(a1),d0
	jne Lsg_b_l_o1
	movw -28(a1),d0
	jne Lsg_b_l_o1
	jra Lsg_b_l_o1n
Lsg_b_l_o1q:
	movl a2,d0
	jne Lsg_b_l_o1n
	movw #-4,a2
	jra Lsg_b_l_o1n
Lsg_b_l_o1:
	btst d0,d1
	jeq Lsg_b_l_o1n
	cmpw #13,d0
	jeq Lsg_b_l_o1q
	jra Lsg_b_l_o1f
Lsg_b_l_o1n:
	movw 64(a1),d0
	jne Lsg_b_l_o2
	movw 128(a1),d0
	jne Lsg_b_l_o2
	movw 192(a1),d0
	jne Lsg_b_l_o2
	movw 256(a1),d0
	jne Lsg_b_l_o2
	movw 320(a1),d0
	jne Lsg_b_l_o2
	movw 384(a1),d0
	jne Lsg_b_l_o2
	movw 448(a1),d0
	jne Lsg_b_l_o2
	jra Lsg_b_l_o2n
Lsg_b_l_o2q:
	movl a2,d0
	jne Lsg_b_l_o2n
	movw #64,a2
	jra Lsg_b_l_o2n
Lsg_b_l_o2:
	btst d0,d1
	jeq Lsg_b_l_o2n
	cmpw #13,d0
	jeq Lsg_b_l_o2q
	jra Lsg_b_l_o2f
Lsg_b_l_o2n:
	movw -64(a1),d0
	jne Lsg_b_l_o3
	movw -128(a1),d0
	jne Lsg_b_l_o3
	movw -192(a1),d0
	jne Lsg_b_l_o3
	movw -256(a1),d0
	jne Lsg_b_l_o3
	movw -320(a1),d0
	jne Lsg_b_l_o3
	movw -384(a1),d0
	jne Lsg_b_l_o3
	movw -448(a1),d0
	jne Lsg_b_l_o3
	jra Lsg_b_l_o3n
Lsg_b_l_o3q:
	movl a2,d0
	jne Lsg_b_l_o3n
	movw #-64,a2
	jra Lsg_b_l_o3n
Lsg_b_l_o3:
	btst d0,d1
	jeq Lsg_b_l_o3n
	cmpw #13,d0
	jeq Lsg_b_l_o3q
	jra Lsg_b_l_o3f
Lsg_b_l_o3n:
	movl a2,d1
	jne Lsg_b_l_q
	movl a0,d1
	jne Lsg_b_l_q
Lsg_b_l_ox:
	movl 908(a4),d0
	addw d0,d0
	addw d0,d0
	lea 2(a3,d0),a2
	movl a2,d0
	subl a1,d0
	jpl Lsg_b_l_kp
	negl d0
Lsg_b_l_kp:
	subqw #4,d0
	jeq Lsg_b_l_k
	subw #56,d0
	jeq Lsg_b_l_k
	subqw #4,d0
	jeq Lsg_b_l_k
	subqw #4,d0
	jne Lsg_no
Lsg_b_l_k:
	tstw (a2)
	jeq Lsg_no
	clrw (a2)
	movl a1,d0
	subl a3,d0
	lsrl #2,d0
	moveq #0,d1
	movl a4,a1
	jbsr _attacked_68k_r
	movw #14,(a2)
	tstl d0
	jne Lsg_no
	jra Lsg_yes
Lsg_b_l_d0f:
	moveq #60,d1
	jra Lsg_b_l_b
Lsg_b_l_d1f:
	moveq #-60,d1
	jra Lsg_b_l_b
Lsg_b_l_d2f:
	moveq #68,d1
	jra Lsg_b_l_b
Lsg_b_l_d3f:
	moveq #-68,d1
Lsg_b_l_b:
	subw d3,d2
	movw #330,d3
	cmpw d2,d3
	jle Lsg_yes
	jra Lsg_b_l_walk
Lsg_b_l_o0f:
	moveq #4,d1
	jra Lsg_b_l_r
Lsg_b_l_o1f:
	moveq #-4,d1
	jra Lsg_b_l_r
Lsg_b_l_o2f:
	moveq #64,d1
	jra Lsg_b_l_r
Lsg_b_l_o3f:
	moveq #-64,d1
Lsg_b_l_r:
	subw d3,d2
	movw #500,d3
	cmpw d2,d3
	jle Lsg_yes
	jra Lsg_b_l_walk
Lsg_b_l_q:
	subw d3,d2
	movw #900,d3
	cmpw d2,d3
	jle Lsg_yes
Lsg_b_l_walk:
	movl a1,a2
Lsg_b_l_w:
	addl d1,a2
	tstw (a2)
	jeq Lsg_b_l_w
	jra Lsg_b_l_lift
Lsg_b_l_n0:
	lea 132(a1),a2
	jra Lsg_b_l_n
Lsg_b_l_n1:
	lea 124(a1),a2
	jra Lsg_b_l_n
Lsg_b_l_n2:
	lea 72(a1),a2
	jra Lsg_b_l_n
Lsg_b_l_n3:
	lea 56(a1),a2
	jra Lsg_b_l_n
Lsg_b_l_n4:
	lea -56(a1),a2
	jra Lsg_b_l_n
Lsg_b_l_n5:
	lea -72(a1),a2
	jra Lsg_b_l_n
Lsg_b_l_n6:
	lea -124(a1),a2
	jra Lsg_b_l_n
Lsg_b_l_n7:
	lea -132(a1),a2
Lsg_b_l_n:
	subw d3,d2
	movw #320,d3
	cmpw d2,d3
	jle Lsg_yes
	jra Lsg_b_l_lift
Lsg_b_l_p0:
	lea 60(a1),a2
	jra Lsg_b_l_p
Lsg_b_l_p1:
	lea 68(a1),a2
Lsg_b_l_p:
	subw d3,d2
	movw #100,d3
	cmpw d2,d3
	jle Lsg_yes
Lsg_b_l_lift:
	movw (a2),-(a7)
	movl a2,-(a7)
	clrw (a2)
	jra Lsg_b_u
Lsg_no:
	moveq #0,d0
	jra Lsg_rs
Lsg_yes:
	moveq #1,d0
Lsg_rs:
	movl (a7)+,a2
Lsg_rl:
	movw (a7)+,(a2)
	movl (a7)+,d1
	jeq Lsg_out
	movl d1,a2
	jra Lsg_rl
Lsg_no0:
	moveq #0,d0
Lsg_out:
	rts
Lsg_yes0:
	moveq #1,d0
	rts
Lsg_special:
	moveq #0,d3
	movb 1(a1),d3
	btst #18,d0
	jeq Lsg_sv
	moveq #1,d3
Lsg_sv:
	addw d3,d3
	movw 0(a0,d3),d2
	moveq #0,d3
	movb 1(a2),d3
	movl d1,-(a7)
	movl d0,d1
	lsll #2,d1
	swap d1
	andw #7,d1
	jeq Lsg_sp
	moveq #0,d3
	movw d1,d3
	addw d3,d3
	movw 0(a0,d3),d3
	addw d3,d2
	subw #100,d2
	jra Lsg_sb
Lsg_sp:
	addw d3,d3
	movw 0(a0,d3),d3
Lsg_sb:
	movl (a7)+,d1
	subw d1,d2
	jlt Lsg_no0
	cmpw d2,d3
	jle Lsg_yes0
	btst #18,d0
	jeq _see_go_68k_r
	moveq #0,d1
	movl d1,-(a7)
	movw (a2),-(a7)
	movl a2,-(a7)
	movw d1,(a2)
	lea -64(a1),a2
	tstb 899(a4)
	jeq Lsg_ep
	lea 64(a1),a2
Lsg_ep:
	movw (a2),-(a7)
	movl a2,-(a7)
	movw d1,(a2)
	jra Lsg_side
Lsg_val:
	.word 0,100,320,330,500,900,20000,0,0,100,320,330,500,900,20000,0
