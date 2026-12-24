| Written for the 68000 by m68k/gen/native000.py (gen_asm68k.py); do not edit.
| legal_not_in_check_68k(b, m): movegen.c legal_not_in_check_c(), the same answer for every board and move.
| Register entry _legal_not_in_check_68k_r: a4 the board, a3 its squares, d0 the move; the answer in d0;
| d0-d3, a0-a2 changed. a0 dir_between from the square of the king, d1 from, d2 the unit step.
	.text
	.align 1
	.globl _legal_not_in_check_68k
	.globl _legal_not_in_check_68k_r
_legal_not_in_check_68k:
	moveml #<a2,a3,a4,d2,d3>,-(a7)
	movl 24(a7),a4
	movl 28(a7),d0
	lea 192(a4),a3
	jbsr _legal_not_in_check_68k_r
	moveml (a7)+,#<a2,a3,a4,d2,d3>
	rts
_legal_not_in_check_68k_r:
	lea _dir_between+119,a0
	moveq #127,d1
	andw d0,d1
	tstb 899(a4)
	jne Lln_b
Lln_w:
	subl 904(a4),a0
	movb 0(a0,d1),d2
	jne Lln_w_line
	btst #18,d0
	jne Lln_ep
	cmpw 906(a4),d1
	jeq Lln_w_king
	moveq #1,d0
	rts
Lln_w_king:
	lslw #2,d1
	lea 2(a3,d1),a2
	clrw (a2)
	andl #0x3f80,d0
	lsrw #7,d0
	moveq #1,d1
	movl a4,a1
	jbsr _attacked_68k_r
	movw #6,(a2)
	eorw #1,d0
	rts
Lln_w_line:
	btst #18,d0
	jne Lln_ep
	andl #0x3f80,d0
	lsrw #7,d0
	cmpb 0(a0,d0),d2
	jeq Lln_w_yes
	extw d2
	movw d2,a1
	addl a1,a1
	addl a1,a1
	addw d1,d1
	addw d1,d1
	lea 2(a3,d1),a0
	movl 904(a4),d0
	addw d0,d0
	addw d0,d0
	lea 2(a3,d0),a2
Lln_w_w1:
	addl a1,a2
	tstw (a2)
	jeq Lln_w_w1
	cmpl a0,a2
	jne Lln_w_yes
Lln_w_w2:
	addl a1,a2
	movw (a2),d0
	jeq Lln_w_w2
	subw #13,d0
	jeq Lln_w_no
	addqw #1,d0
	jeq Lln_w_rook
	addqw #1,d0
	jne Lln_w_yes
	btst #0,d2
	jeq Lln_w_yes
	addqw #1,d2
	jeq Lln_w_yes
	subqw #2,d2
	jeq Lln_w_yes
Lln_w_no:
	moveq #0,d0
	rts
Lln_w_rook:
	btst #0,d2
	jeq Lln_w_no
	addqw #1,d2
	jeq Lln_w_no
	subqw #2,d2
	jeq Lln_w_no
Lln_w_yes:
	moveq #1,d0
	rts
Lln_b:
	subl 908(a4),a0
	movb 0(a0,d1),d2
	jne Lln_b_line
	btst #18,d0
	jne Lln_ep
	cmpw 910(a4),d1
	jeq Lln_b_king
	moveq #1,d0
	rts
Lln_b_king:
	lslw #2,d1
	lea 2(a3,d1),a2
	clrw (a2)
	andl #0x3f80,d0
	lsrw #7,d0
	moveq #0,d1
	movl a4,a1
	jbsr _attacked_68k_r
	movw #14,(a2)
	eorw #1,d0
	rts
Lln_b_line:
	btst #18,d0
	jne Lln_ep
	andl #0x3f80,d0
	lsrw #7,d0
	cmpb 0(a0,d0),d2
	jeq Lln_b_yes
	extw d2
	movw d2,a1
	addl a1,a1
	addl a1,a1
	addw d1,d1
	addw d1,d1
	lea 2(a3,d1),a0
	movl 908(a4),d0
	addw d0,d0
	addw d0,d0
	lea 2(a3,d0),a2
Lln_b_w1:
	addl a1,a2
	tstw (a2)
	jeq Lln_b_w1
	cmpl a0,a2
	jne Lln_b_yes
Lln_b_w2:
	addl a1,a2
	movw (a2),d0
	jeq Lln_b_w2
	subqw #5,d0
	jeq Lln_b_no
	addqw #1,d0
	jeq Lln_b_rook
	addqw #1,d0
	jne Lln_b_yes
	btst #0,d2
	jeq Lln_b_yes
	addqw #1,d2
	jeq Lln_b_yes
	subqw #2,d2
	jeq Lln_b_yes
Lln_b_no:
	moveq #0,d0
	rts
Lln_b_rook:
	btst #0,d2
	jeq Lln_b_no
	addqw #1,d2
	jeq Lln_b_no
	subqw #2,d2
	jeq Lln_b_no
Lln_b_yes:
	moveq #1,d0
	rts
Lln_ep:
	movl d0,-(a7)
	movl a4,-(a7)
	jbsr _legal_by_make
	addql #8,a7
	rts
