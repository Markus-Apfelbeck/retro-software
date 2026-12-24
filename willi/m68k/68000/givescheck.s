| Written for the 68000 by m68k/gen/native000.py (gen_asm68k.py); do not edit.
| gives_check_68k(b, m): movegen.c gives_check_c(), the same answer; castling and en passant go to the C.
| Register entry _gives_check_68k_r: a4 the board, a3 its squares, d0 the move; the answer in d0;
| d0-d3, a0-a2 changed. Two reads of one table settle most moves: by the difference of a square and the
| square of the enemy king it says which pieces of a colour on that square aim at the king, one bit a kind,
| and with a slider bit set that the two stand on one line (for a discovered check).
| d1 from, d2 to, d3 the piece, a0 the table from the square of the king, a1 dir_between from there.
	.text
	.align 1
	.globl _gives_check_68k
	.globl _gives_check_68k_r
_gives_check_68k:
	movl 8(a7),d0
	andl #786432,d0
	jne _gives_check_c
	moveml #<a2,a3,a4,d2,d3>,-(a7)
	movl 24(a7),a4
	movl 28(a7),d0
	lea 192(a4),a3
	movl d0,d1
	andl #114688,d1
	jne Lgkc_special
Lgkc_go:
	moveq #0,d2
	movw d0,d2
	andw #0x3f80,d2
	lsrw #7,d2
	moveq #127,d1
	andw d0,d1
	movl d1,d3
	addw d3,d3
	addw d3,d3
	movb 3(a3,d3),d3
Lgkc_kind:
	tstb 899(a4)
	jne Lgkc_b
	lea Lgk_w+119,a0
	subl 908(a4),a0
	btst d3,0(a0,d2)
	jeq Lgkc_disc
	jra Lgkc_direct
Lgkc_b:
	lea Lgk_b+119,a0
	subl 904(a4),a0
	btst d3,0(a0,d2)
	jne Lgkc_direct
Lgkc_disc:
	moveq #0x18,d0
	andb 0(a0,d1),d0
	jne Lgkc_line
	moveq #0,d0
	moveml (a7)+,#<a2,a3,a4,d2,d3>
	rts
Lgkc_direct:
	andw #7,d3
	subqw #3,d3
	jcs Lgkc_yes
	lea _dir_between+119,a1
	lea 904(a4),a2
	tstb 899(a4)
	jne Lgkc_dk
	addql #4,a2
Lgkc_dk:
	movl (a2),d0
	subl d0,a1
	movb 0(a1,d2),d3
	extw d3
	movw d3,a1
	addl a1,a1
	addl a1,a1
	addw d0,d0
	addw d0,d0
	lea 2(a3,d0),a2
	movl d1,d0
	addw d0,d0
	addw d0,d0
	lsll #2,d2
	movl a3,-(a7)
	lea 2(a3,d0),a3
	movl d2,d0
	addl (a7),d0
	addql #2,d0
Lgkc_w:
	addl a1,a2
	cmpl a2,d0
	jeq Lgkc_seen
	tstw (a2)
	jeq Lgkc_w
	cmpl a3,a2
	jeq Lgkc_w
	movl (a7)+,a3
	lsrw #2,d2
	jra Lgkc_disc
Lgkc_seen:
	movl (a7)+,a3
Lgkc_yes:
	moveq #1,d0
	moveml (a7)+,#<a2,a3,a4,d2,d3>
	rts
Lgkc_line:
	lea _dir_between+119,a1
	lea 904(a4),a2
	tstb 899(a4)
	jne Lgkc_lk
	addql #4,a2
Lgkc_lk:
	movl (a2),d0
	subl d0,a1
	movb 0(a1,d1),d3
	cmpb 0(a1,d2),d3
	jeq Lgkc_no
	extw d3
	movw d3,a1
	addl a1,a1
	addl a1,a1
	addw d0,d0
	addw d0,d0
	lea 2(a3,d0),a2
	addw d1,d1
	addw d1,d1
	lea 2(a3,d1),a0
Lgkc_l1:
	addl a1,a2
	tstw (a2)
	jeq Lgkc_l1
	cmpl a0,a2
	jne Lgkc_no
Lgkc_l2:
	addl a1,a2
	movw (a2),d0
	jeq Lgkc_l2
	tstb 899(a4)
	jeq Lgkc_l3
	subqw #8,d0
Lgkc_l3:
	cmpw #5,d0
	jeq Lgkc_yes
	btst #0,d3
	jeq Lgkc_l4
	cmpw #1,d3
	jeq Lgkc_l4
	cmpw #-1,d3
	jeq Lgkc_l4
	cmpw #3,d0
	jeq Lgkc_yes
	jra Lgkc_no
Lgkc_l4:
	cmpw #4,d0
	jeq Lgkc_yes
Lgkc_no:
	moveq #0,d0
	moveml (a7)+,#<a2,a3,a4,d2,d3>
	rts
Lgkc_special:
	moveq #0,d2
	movw d0,d2
	andw #0x3f80,d2
	lsrw #7,d2
	movl d0,d3
	lsll #2,d3
	swap d3
	andw #7,d3
	moveq #127,d1
	andw d0,d1
	jra Lgkc_kind
_gives_check_68k_r:
	movl d0,d1
	andl #901120,d1
	jne Lgkr_special
Lgkr_go:
	moveq #0,d2
	movw d0,d2
	andw #0x3f80,d2
	lsrw #7,d2
	moveq #127,d1
	andw d0,d1
	movl d1,d3
	addw d3,d3
	addw d3,d3
	movb 3(a3,d3),d3
Lgkr_kind:
	tstb 899(a4)
	jne Lgkr_b
	lea Lgk_w+119,a0
	subl 908(a4),a0
	btst d3,0(a0,d2)
	jeq Lgkr_disc
	jra Lgkr_direct
Lgkr_b:
	lea Lgk_b+119,a0
	subl 904(a4),a0
	btst d3,0(a0,d2)
	jne Lgkr_direct
Lgkr_disc:
	moveq #0x18,d0
	andb 0(a0,d1),d0
	jne Lgkr_line
	moveq #0,d0
	rts
Lgkr_direct:
	andw #7,d3
	subqw #3,d3
	jcs Lgkr_yes
	lea _dir_between+119,a1
	lea 904(a4),a2
	tstb 899(a4)
	jne Lgkr_dk
	addql #4,a2
Lgkr_dk:
	movl (a2),d0
	subl d0,a1
	movb 0(a1,d2),d3
	extw d3
	movw d3,a1
	addl a1,a1
	addl a1,a1
	addw d0,d0
	addw d0,d0
	lea 2(a3,d0),a2
	movl d1,d0
	addw d0,d0
	addw d0,d0
	lsll #2,d2
	movl a3,-(a7)
	lea 2(a3,d0),a3
	movl d2,d0
	addl (a7),d0
	addql #2,d0
Lgkr_w:
	addl a1,a2
	cmpl a2,d0
	jeq Lgkr_seen
	tstw (a2)
	jeq Lgkr_w
	cmpl a3,a2
	jeq Lgkr_w
	movl (a7)+,a3
	lsrw #2,d2
	jra Lgkr_disc
Lgkr_seen:
	movl (a7)+,a3
Lgkr_yes:
	moveq #1,d0
	rts
Lgkr_line:
	lea _dir_between+119,a1
	lea 904(a4),a2
	tstb 899(a4)
	jne Lgkr_lk
	addql #4,a2
Lgkr_lk:
	movl (a2),d0
	subl d0,a1
	movb 0(a1,d1),d3
	cmpb 0(a1,d2),d3
	jeq Lgkr_no
	extw d3
	movw d3,a1
	addl a1,a1
	addl a1,a1
	addw d0,d0
	addw d0,d0
	lea 2(a3,d0),a2
	addw d1,d1
	addw d1,d1
	lea 2(a3,d1),a0
Lgkr_l1:
	addl a1,a2
	tstw (a2)
	jeq Lgkr_l1
	cmpl a0,a2
	jne Lgkr_no
Lgkr_l2:
	addl a1,a2
	movw (a2),d0
	jeq Lgkr_l2
	tstb 899(a4)
	jeq Lgkr_l3
	subqw #8,d0
Lgkr_l3:
	cmpw #5,d0
	jeq Lgkr_yes
	btst #0,d3
	jeq Lgkr_l4
	cmpw #1,d3
	jeq Lgkr_l4
	cmpw #-1,d3
	jeq Lgkr_l4
	cmpw #3,d0
	jeq Lgkr_yes
	jra Lgkr_no
Lgkr_l4:
	cmpw #4,d0
	jeq Lgkr_yes
Lgkr_no:
	moveq #0,d0
	rts
Lgkr_special:
	movl d0,d1
	andl #786432,d1
	jeq Lgkr_promo
	movl d0,-(a7)
	movl a4,-(a7)
	jsr _gives_check_c
	addql #8,a7
	rts
Lgkr_promo:
	moveq #0,d2
	movw d0,d2
	andw #0x3f80,d2
	lsrw #7,d2
	movl d0,d3
	lsll #2,d3
	swap d3
	andw #7,d3
	moveq #127,d1
	andw d0,d1
	jra Lgkr_kind
Lgk_w:
	.byte 40,0,0,0,0,0,0,48,0,0,0,0,0,0,40,0
	.byte 0,40,0,0,0,0,0,48,0,0,0,0,0,40,0,0
	.byte 0,0,40,0,0,0,0,48,0,0,0,0,40,0,0,0
	.byte 0,0,0,40,0,0,0,48,0,0,0,40,0,0,0,0
	.byte 0,0,0,0,40,0,0,48,0,0,40,0,0,0,0,0
	.byte 0,0,0,0,0,40,4,48,4,40,0,0,0,0,0,0
	.byte 0,0,0,0,0,4,42,48,42,4,0,0,0,0,0,0
	.byte 48,48,48,48,48,48,48,0,48,48,48,48,48,48,48,0
	.byte 0,0,0,0,0,4,40,48,40,4,0,0,0,0,0,0
	.byte 0,0,0,0,0,40,4,48,4,40,0,0,0,0,0,0
	.byte 0,0,0,0,40,0,0,48,0,0,40,0,0,0,0,0
	.byte 0,0,0,40,0,0,0,48,0,0,0,40,0,0,0,0
	.byte 0,0,40,0,0,0,0,48,0,0,0,0,40,0,0,0
	.byte 0,40,0,0,0,0,0,48,0,0,0,0,0,40,0,0
	.byte 40,0,0,0,0,0,0,48,0,0,0,0,0,0,40,0
Lgk_b:
	.byte 40,0,0,0,0,0,0,48,0,0,0,0,0,0,40,0
	.byte 0,40,0,0,0,0,0,48,0,0,0,0,0,40,0,0
	.byte 0,0,40,0,0,0,0,48,0,0,0,0,40,0,0,0
	.byte 0,0,0,40,0,0,0,48,0,0,0,40,0,0,0,0
	.byte 0,0,0,0,40,0,0,48,0,0,40,0,0,0,0,0
	.byte 0,0,0,0,0,40,4,48,4,40,0,0,0,0,0,0
	.byte 0,0,0,0,0,4,40,48,40,4,0,0,0,0,0,0
	.byte 48,48,48,48,48,48,48,0,48,48,48,48,48,48,48,0
	.byte 0,0,0,0,0,4,42,48,42,4,0,0,0,0,0,0
	.byte 0,0,0,0,0,40,4,48,4,40,0,0,0,0,0,0
	.byte 0,0,0,0,40,0,0,48,0,0,40,0,0,0,0,0
	.byte 0,0,0,40,0,0,0,48,0,0,0,40,0,0,0,0
	.byte 0,0,40,0,0,0,0,48,0,0,0,0,40,0,0,0
	.byte 0,40,0,0,0,0,0,48,0,0,0,0,0,40,0,0
	.byte 40,0,0,0,0,0,0,48,0,0,0,0,0,0,40,0
