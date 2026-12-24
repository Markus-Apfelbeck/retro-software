| Written for the 68000 by m68k/gen/native000.py (gen_asm68k.py); do not edit.
| pick_quiets_68k(b, moves, scores, n, tried, aside_top, nunder, hist): search.c pick_quiets_c(), the same.
| One test asks for promotion and capture together; the moves of a piece follow one another, so the row of
| the history is looked up when the from square changes.
| a0 scores, a1 the row, a2 moves kept, a3 the low word of the cell of a1, a4 hist, a5 the last from square,
| a6 moves; d3 the count, d4-d7 the moves tried.
	.text
	.align 1
	.globl _pick_quiets_68k
_pick_quiets_68k:
	moveml #<a2,a3,a4,a5,a6,d2,d3,d4,d5,d6,d7>,-(a7)
	movl 48(a7),a3
	lea 194(a3),a3
	movl 52(a7),a6
	movl a6,a2
	movl 56(a7),a0
	movl 60(a7),d3
	movl 64(a7),a1
	moveml (a1),#<d4,d5,d6,d7>
	movl 76(a7),a4
	movw #-1,a5
	subqw #1,d3
	jlt Lpq_out
Lpq_l:
	movl (a6)+,d2
	movl d2,d0
	andl #245760,d0
	jne Lpq_other
	cmpl d4,d2
	jeq Lpq_n
	cmpl d5,d2
	jeq Lpq_n
	cmpl d6,d2
	jeq Lpq_n
	cmpl d7,d2
	jeq Lpq_n
	movl d2,(a2)+
	moveq #127,d1
	andw d2,d1
	cmpw d1,a5
	jne Lpq_from
Lpq_row:
	movw d2,d0
	lsrw #5,d0
	andw #0x1fc,d0
	movl 0(a1,d0),(a0)+
Lpq_n:
	dbra d3,Lpq_l
Lpq_out:
	movl a2,d0
	subl 52(a7),d0
	asrl #2,d0
	moveml (a7)+,#<a2,a3,a4,a5,a6,d2,d3,d4,d5,d6,d7>
	rts
Lpq_from:
	movw d1,a5
	addw d1,d1
	addw d1,d1
	movw 0(a3,d1),d1
	lslw #8,d1
	addw d1,d1
	lea 0(a4,d1),a1
	jra Lpq_row
Lpq_other:
	andl #114688,d0
	jeq Lpq_n
	cmpl #81920,d0
	jeq Lpq_n
	cmpl d4,d2
	jeq Lpq_n
	movl a1,-(a7)
	movl 76(a7),a1
	movl (a1),d0
	addql #1,(a1)
	addl d0,d0
	addl d0,d0
	movl 72(a7),a1
	subl d0,a1
	movl d2,(a1)
	movl (a7)+,a1
	jra Lpq_n
