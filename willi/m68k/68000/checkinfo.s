| Written for the 68000 by m68k/gen/native000.py (gen_asm68k.py); do not edit.
| check_info_68k(b, ci): movegen.c check_info_c(), the same checkers and pins in the same order.
| Most enemy pieces are on no line through the king: the loop over them is a load, a look into dir_between[]
| and a dbne. On a line the first piece is asked for, not each square compared with the slider.
| a0 the low word of the cell of a1, a1 ci, a2 the enemy list, a3 dir_between around the king, a4 the king * 4,
| d3 checkers, d4 pins * 4, d5 the count.
	.text
	.align 1
	.globl _check_info_68k
_check_info_68k:
	movl 4(a7),a0
	movl 8(a7),a1
	moveml #<a2,a3,a4,d2,d3,d4,d5,d6>,-(a7)
	moveq #0,d3
	moveq #0,d4
	tstb 899(a0)
	jne Lci_b
Lci_w:
	movl 904(a0),d2
	lea _dir_between+119,a3
	subl d2,a3
	movl d2,d1
	addw d1,d1
	addw d1,d1
	lea 0(a0,d1),a4
	lea 194(a4),a4
	moveq #9,d0
	cmpb 61(a4),d0
	jeq Lci_w_p0
Lci_w_p0x:
	cmpb 69(a4),d0
	jeq Lci_w_p1
Lci_w_p1x:
	tstb 1651(a0)
	jeq Lci_w_s
	addqw #1,d0
	cmpb 133(a4),d0
	jeq Lci_w_n0
Lci_w_n0x:
	cmpb 125(a4),d0
	jeq Lci_w_n1
Lci_w_n1x:
	cmpb 73(a4),d0
	jeq Lci_w_n2
Lci_w_n2x:
	cmpb 57(a4),d0
	jeq Lci_w_n3
Lci_w_n3x:
	cmpb -55(a4),d0
	jeq Lci_w_n4
Lci_w_n4x:
	cmpb -71(a4),d0
	jeq Lci_w_n5
Lci_w_n5x:
	cmpb -123(a4),d0
	jeq Lci_w_n6
Lci_w_n6x:
	cmpb -131(a4),d0
	jeq Lci_w_n7
Lci_w_n7x:
Lci_w_s:
	movl d1,a4
	lea 976(a0),a2
	movw 1046(a0),d5
	subqw #1,d5
	lea 194(a0),a0
Lci_w_l:
	movl (a2)+,d1
	movb 0(a3,d1),d0
	dbne d5,Lci_w_l
	jeq Lci_end
	addw d1,d1
	addw d1,d1
	movl d1,d2
	movw 0(a0,d1),d6
	andw #7,d6
	subqw #3,d6
	cmpw #2,d6
	jhi Lci_w_x
	extw d0
	cmpw #2,d6
	jeq Lci_w_k
	btst #0,d0
	jeq Lci_w_o
	movw d0,d1
	addqw #1,d1
	cmpw #2,d1
	jls Lci_w_o
	tstw d6
	jne Lci_w_x
	jra Lci_w_k
Lci_w_o:
	tstw d6
	jeq Lci_w_x
Lci_w_k:
	addw d0,d0
	addw d0,d0
	movl a4,d1
Lci_w_1:
	addw d0,d1
	movw 0(a0,d1),d6
	jeq Lci_w_1
	cmpw d2,d1
	jeq Lci_w_c
	cmpw #8,d6
	jhi Lci_w_x
	movl d1,d6
Lci_w_2:
	addw d0,d1
	tstw 0(a0,d1)
	jeq Lci_w_2
	cmpw d2,d1
	jne Lci_w_x
	lsrw #2,d6
	movl d6,12(a1,d4)
	asrw #2,d0
	extl d0
	movl d0,44(a1,d4)
	addqw #4,d4
Lci_w_x:
	dbra d5,Lci_w_l
Lci_end:
	movl d3,(a1)
	lsrw #2,d4
	movl d4,8(a1)
	moveml (a7)+,#<a2,a3,a4,d2,d3,d4,d5,d6>
	rts
Lci_w_c:
	addqw #1,d3
	lsrw #2,d1
	movl d1,4(a1)
	jra Lci_w_x
Lci_w_p0:
	addqw #1,d3
	moveq #15,d6
	addl d2,d6
	movl d6,4(a1)
	jra Lci_w_p0x
Lci_w_p1:
	addqw #1,d3
	moveq #17,d6
	addl d2,d6
	movl d6,4(a1)
	jra Lci_w_p1x
Lci_w_n0:
	addqw #1,d3
	moveq #33,d6
	addl d2,d6
	movl d6,4(a1)
	jra Lci_w_n0x
Lci_w_n1:
	addqw #1,d3
	moveq #31,d6
	addl d2,d6
	movl d6,4(a1)
	jra Lci_w_n1x
Lci_w_n2:
	addqw #1,d3
	moveq #18,d6
	addl d2,d6
	movl d6,4(a1)
	jra Lci_w_n2x
Lci_w_n3:
	addqw #1,d3
	moveq #14,d6
	addl d2,d6
	movl d6,4(a1)
	jra Lci_w_n3x
Lci_w_n4:
	addqw #1,d3
	moveq #-14,d6
	addl d2,d6
	movl d6,4(a1)
	jra Lci_w_n4x
Lci_w_n5:
	addqw #1,d3
	moveq #-18,d6
	addl d2,d6
	movl d6,4(a1)
	jra Lci_w_n5x
Lci_w_n6:
	addqw #1,d3
	moveq #-31,d6
	addl d2,d6
	movl d6,4(a1)
	jra Lci_w_n6x
Lci_w_n7:
	addqw #1,d3
	moveq #-33,d6
	addl d2,d6
	movl d6,4(a1)
	jra Lci_w_n7x
Lci_b:
	movl 908(a0),d2
	lea _dir_between+119,a3
	subl d2,a3
	movl d2,d1
	addw d1,d1
	addw d1,d1
	lea 0(a0,d1),a4
	lea 194(a4),a4
	moveq #1,d0
	cmpb -59(a4),d0
	jeq Lci_b_p0
Lci_b_p0x:
	cmpb -67(a4),d0
	jeq Lci_b_p1
Lci_b_p1x:
	tstb 1619(a0)
	jeq Lci_b_s
	addqw #1,d0
	cmpb 133(a4),d0
	jeq Lci_b_n0
Lci_b_n0x:
	cmpb 125(a4),d0
	jeq Lci_b_n1
Lci_b_n1x:
	cmpb 73(a4),d0
	jeq Lci_b_n2
Lci_b_n2x:
	cmpb 57(a4),d0
	jeq Lci_b_n3
Lci_b_n3x:
	cmpb -55(a4),d0
	jeq Lci_b_n4
Lci_b_n4x:
	cmpb -71(a4),d0
	jeq Lci_b_n5
Lci_b_n5x:
	cmpb -123(a4),d0
	jeq Lci_b_n6
Lci_b_n6x:
	cmpb -131(a4),d0
	jeq Lci_b_n7
Lci_b_n7x:
Lci_b_s:
	movl d1,a4
	lea 912(a0),a2
	movw 1042(a0),d5
	subqw #1,d5
	lea 194(a0),a0
Lci_b_l:
	movl (a2)+,d1
	movb 0(a3,d1),d0
	dbne d5,Lci_b_l
	jeq Lci_end
	addw d1,d1
	addw d1,d1
	movl d1,d2
	movw 0(a0,d1),d6
	andw #7,d6
	subqw #3,d6
	cmpw #2,d6
	jhi Lci_b_x
	extw d0
	cmpw #2,d6
	jeq Lci_b_k
	btst #0,d0
	jeq Lci_b_o
	movw d0,d1
	addqw #1,d1
	cmpw #2,d1
	jls Lci_b_o
	tstw d6
	jne Lci_b_x
	jra Lci_b_k
Lci_b_o:
	tstw d6
	jeq Lci_b_x
Lci_b_k:
	addw d0,d0
	addw d0,d0
	movl a4,d1
Lci_b_1:
	addw d0,d1
	movw 0(a0,d1),d6
	jeq Lci_b_1
	cmpw d2,d1
	jeq Lci_b_c
	cmpw #8,d6
	jcs Lci_b_x
	movl d1,d6
Lci_b_2:
	addw d0,d1
	tstw 0(a0,d1)
	jeq Lci_b_2
	cmpw d2,d1
	jne Lci_b_x
	lsrw #2,d6
	movl d6,12(a1,d4)
	asrw #2,d0
	extl d0
	movl d0,44(a1,d4)
	addqw #4,d4
Lci_b_x:
	dbra d5,Lci_b_l
	jra Lci_end
Lci_b_c:
	addqw #1,d3
	lsrw #2,d1
	movl d1,4(a1)
	jra Lci_b_x
Lci_b_p0:
	addqw #1,d3
	moveq #-15,d6
	addl d2,d6
	movl d6,4(a1)
	jra Lci_b_p0x
Lci_b_p1:
	addqw #1,d3
	moveq #-17,d6
	addl d2,d6
	movl d6,4(a1)
	jra Lci_b_p1x
Lci_b_n0:
	addqw #1,d3
	moveq #33,d6
	addl d2,d6
	movl d6,4(a1)
	jra Lci_b_n0x
Lci_b_n1:
	addqw #1,d3
	moveq #31,d6
	addl d2,d6
	movl d6,4(a1)
	jra Lci_b_n1x
Lci_b_n2:
	addqw #1,d3
	moveq #18,d6
	addl d2,d6
	movl d6,4(a1)
	jra Lci_b_n2x
Lci_b_n3:
	addqw #1,d3
	moveq #14,d6
	addl d2,d6
	movl d6,4(a1)
	jra Lci_b_n3x
Lci_b_n4:
	addqw #1,d3
	moveq #-14,d6
	addl d2,d6
	movl d6,4(a1)
	jra Lci_b_n4x
Lci_b_n5:
	addqw #1,d3
	moveq #-18,d6
	addl d2,d6
	movl d6,4(a1)
	jra Lci_b_n5x
Lci_b_n6:
	addqw #1,d3
	moveq #-31,d6
	addl d2,d6
	movl d6,4(a1)
	jra Lci_b_n6x
Lci_b_n7:
	addqw #1,d3
	moveq #-33,d6
	addl d2,d6
	movl d6,4(a1)
	jra Lci_b_n7x
