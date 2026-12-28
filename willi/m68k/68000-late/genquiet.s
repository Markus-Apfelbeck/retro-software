| Written for the 68000 by m68k/gen/native000.py (gen_asm68k.py); do not edit.
| gen_quiets_68k(b, ci, moves, tried, hist): for a side not in check, what gen_legal_ci() and then pick_quiets_c()
| (search.c) leave, the same moves in the same order: the legal quiet moves but the four of tried[], each with the entry
| of hist[16][128] for its piece and target 1,024 bytes behind it. The count, or -1 with a pawn before its promotion.
| Of most men every move stands. Those that ask for more, the king, pinned men and those of tried[], have a bit in
| the low half of d7, the pinned also in the high half (the steps of the king are asked for at once, king_steps_68k_r); it is shifted by one a man, which brings the second
| bit to bit 15 when the first has left. Their moves are looked over once more (Lgq_seg).
| a0 the cell on a ray, a1 moves out, a2 the men, a3 the cell of the man, a4 the cell of a1, a5 scores out, a6 from a cell
| to hist; d1 men left, d2 the move, d3 the step, d4 the same in a move, d5 the move to the square itself, d6 from a cell to
| the entry of hist.
	.text
	.align 1
	.globl _gen_quiets_68k
_gen_quiets_68k:
	moveml #<a2,a3,a4,a5,a6,d2,d3,d4,d5,d6,d7>,-(a7)
	subql #8,a7
	movl 56(a7),a4
	lea 194(a4),a4
	movl 64(a7),a1
	lea 1024(a1),a5
	movl 72(a7),a6
	subl a4,a6
	moveq #0,d7
	lea 856(a4),a0
	movl 68(a7),a3
	movl (a3)+,d0
	jeq Lgq_t0
	andw #127,d0
	addw d0,d0
	addw d0,d0
	movw 0(a0,d0.w),d0
	bset d0,d7
Lgq_t0:
	movl (a3)+,d0
	jeq Lgq_t1
	andw #127,d0
	addw d0,d0
	addw d0,d0
	movw 0(a0,d0.w),d0
	bset d0,d7
Lgq_t1:
	movl (a3)+,d0
	jeq Lgq_t2
	andw #127,d0
	addw d0,d0
	addw d0,d0
	movw 0(a0,d0.w),d0
	bset d0,d7
Lgq_t2:
	movl (a3)+,d0
	jeq Lgq_t3
	andw #127,d0
	addw d0,d0
	addw d0,d0
	movw 0(a0,d0.w),d0
	bset d0,d7
Lgq_t3:
	lea 718(a4),a2
	movw 848(a4),d1
	movw 712(a4),d0
	tstb 705(a4)
	jeq Lgq_w
	lea 64(a2),a2
	movw 852(a4),d1
	movw 716(a4),d0
Lgq_w:
	addw d0,d0
	addw d0,d0
	movw 0(a0,d0.w),d0
	bset d0,d7
	movl 60(a7),a3
	movl 8(a3),d2
	jeq Lgq_go
	lea 12(a3),a3
	subqw #1,d2
Lgq_pin:
	movl (a3)+,d0
	addw d0,d0
	addw d0,d0
	movw 0(a0,d0.w),d0
	bset d0,d7
	addw #16,d0
	bset d0,d7
	dbra d2,Lgq_pin
Lgq_go:
	moveq #0,d5
	subqw #1,d1
Lgq_man:
	movl (a2)+,d0
	movw d0,d5
	lslw #7,d5
	orw d0,d5
	addw d0,d0
	addw d0,d0
	lea 0(a4,d0.w),a3
	movw (a3),d0
	moveq #0,d6
	movw d0,d6
	lslw #8,d6
	addw d6,d6
	addl a6,d6
	lsrl #1,d7
	jcc Lgq_free
	bset #31,d7
	movl a1,0(a7)
Lgq_free:
	andw #7,d0
	subqw #1,d0
	jeq Lgq_pawn
	subqw #1,d0
	jeq Lgq_knight
	subqw #1,d0
	jeq Lgq_bishop
	subqw #1,d0
	jeq Lgq_rook
	subqw #2,d0
	jeq Lgq_king
	movl a3,a0
	movl d5,d2
	moveq #4,d3
	movw #128,d4
	jra Lgq_q0e
Lgq_q0:
	movl d2,(a1)+
	movl 0(a0,d6),(a5)+
Lgq_q0e:
	addw d4,d2
	addw d3,a0
	tstw (a0)
	jeq Lgq_q0
	movl a3,a0
	movl d5,d2
	moveq #-4,d3
	movw #-128,d4
	jra Lgq_q1e
Lgq_q1:
	movl d2,(a1)+
	movl 0(a0,d6),(a5)+
Lgq_q1e:
	addw d4,d2
	addw d3,a0
	tstw (a0)
	jeq Lgq_q1
	movl a3,a0
	movl d5,d2
	moveq #64,d3
	movw #2048,d4
	jra Lgq_q2e
Lgq_q2:
	movl d2,(a1)+
	movl 0(a0,d6),(a5)+
Lgq_q2e:
	addw d4,d2
	addw d3,a0
	tstw (a0)
	jeq Lgq_q2
	movl a3,a0
	movl d5,d2
	moveq #-64,d3
	movw #-2048,d4
	jra Lgq_q3e
Lgq_q3:
	movl d2,(a1)+
	movl 0(a0,d6),(a5)+
Lgq_q3e:
	addw d4,d2
	addw d3,a0
	tstw (a0)
	jeq Lgq_q3
	movl a3,a0
	movl d5,d2
	moveq #60,d3
	movw #1920,d4
	jra Lgq_q4e
Lgq_q4:
	movl d2,(a1)+
	movl 0(a0,d6),(a5)+
Lgq_q4e:
	addw d4,d2
	addw d3,a0
	tstw (a0)
	jeq Lgq_q4
	movl a3,a0
	movl d5,d2
	moveq #-60,d3
	movw #-1920,d4
	jra Lgq_q5e
Lgq_q5:
	movl d2,(a1)+
	movl 0(a0,d6),(a5)+
Lgq_q5e:
	addw d4,d2
	addw d3,a0
	tstw (a0)
	jeq Lgq_q5
	movl a3,a0
	movl d5,d2
	moveq #68,d3
	movw #2176,d4
	jra Lgq_q6e
Lgq_q6:
	movl d2,(a1)+
	movl 0(a0,d6),(a5)+
Lgq_q6e:
	addw d4,d2
	addw d3,a0
	tstw (a0)
	jeq Lgq_q6
	movl a3,a0
	movl d5,d2
	moveq #-68,d3
	movw #-2176,d4
	jra Lgq_q7e
Lgq_q7:
	movl d2,(a1)+
	movl 0(a0,d6),(a5)+
Lgq_q7e:
	addw d4,d2
	addw d3,a0
	tstw (a0)
	jeq Lgq_q7
Lgq_next:
	tstl d7
	jmi Lgq_seg
	dbra d1,Lgq_man
	jra Lgq_castle
Lgq_rook:
	movl a3,a0
	movl d5,d2
	moveq #4,d3
	movw #128,d4
	jra Lgq_r0e
Lgq_r0:
	movl d2,(a1)+
	movl 0(a0,d6),(a5)+
Lgq_r0e:
	addw d4,d2
	addw d3,a0
	tstw (a0)
	jeq Lgq_r0
	movl a3,a0
	movl d5,d2
	moveq #-4,d3
	movw #-128,d4
	jra Lgq_r1e
Lgq_r1:
	movl d2,(a1)+
	movl 0(a0,d6),(a5)+
Lgq_r1e:
	addw d4,d2
	addw d3,a0
	tstw (a0)
	jeq Lgq_r1
	movl a3,a0
	movl d5,d2
	moveq #64,d3
	movw #2048,d4
	jra Lgq_r2e
Lgq_r2:
	movl d2,(a1)+
	movl 0(a0,d6),(a5)+
Lgq_r2e:
	addw d4,d2
	addw d3,a0
	tstw (a0)
	jeq Lgq_r2
	movl a3,a0
	movl d5,d2
	moveq #-64,d3
	movw #-2048,d4
	jra Lgq_r3e
Lgq_r3:
	movl d2,(a1)+
	movl 0(a0,d6),(a5)+
Lgq_r3e:
	addw d4,d2
	addw d3,a0
	tstw (a0)
	jeq Lgq_r3
	tstl d7
	jmi Lgq_seg
	dbra d1,Lgq_man
	jra Lgq_castle
Lgq_bishop:
	movl a3,a0
	movl d5,d2
	moveq #60,d3
	movw #1920,d4
	jra Lgq_b0e
Lgq_b0:
	movl d2,(a1)+
	movl 0(a0,d6),(a5)+
Lgq_b0e:
	addw d4,d2
	addw d3,a0
	tstw (a0)
	jeq Lgq_b0
	movl a3,a0
	movl d5,d2
	moveq #68,d3
	movw #2176,d4
	jra Lgq_b1e
Lgq_b1:
	movl d2,(a1)+
	movl 0(a0,d6),(a5)+
Lgq_b1e:
	addw d4,d2
	addw d3,a0
	tstw (a0)
	jeq Lgq_b1
	movl a3,a0
	movl d5,d2
	moveq #-60,d3
	movw #-1920,d4
	jra Lgq_b2e
Lgq_b2:
	movl d2,(a1)+
	movl 0(a0,d6),(a5)+
Lgq_b2e:
	addw d4,d2
	addw d3,a0
	tstw (a0)
	jeq Lgq_b2
	movl a3,a0
	movl d5,d2
	moveq #-68,d3
	movw #-2176,d4
	jra Lgq_b3e
Lgq_b3:
	movl d2,(a1)+
	movl 0(a0,d6),(a5)+
Lgq_b3e:
	addw d4,d2
	addw d3,a0
	tstw (a0)
	jeq Lgq_b3
	tstl d7
	jmi Lgq_seg
	dbra d1,Lgq_man
	jra Lgq_castle
Lgq_knight:
	moveq #0,d2
	lea 0(a3,d6),a0
	tstw 132(a3)
	jne Lgq_kn0
	movw d5,d2
	addw #4224,d2
	movl d2,(a1)+
	movl 132(a0),(a5)+
Lgq_kn0:
	tstw 124(a3)
	jne Lgq_kn1
	movw d5,d2
	addw #3968,d2
	movl d2,(a1)+
	movl 124(a0),(a5)+
Lgq_kn1:
	tstw 72(a3)
	jne Lgq_kn2
	movw d5,d2
	addw #2304,d2
	movl d2,(a1)+
	movl 72(a0),(a5)+
Lgq_kn2:
	tstw 56(a3)
	jne Lgq_kn3
	movw d5,d2
	addw #1792,d2
	movl d2,(a1)+
	movl 56(a0),(a5)+
Lgq_kn3:
	tstw -56(a3)
	jne Lgq_kn4
	movw d5,d2
	addw #-1792,d2
	movl d2,(a1)+
	movl -56(a0),(a5)+
Lgq_kn4:
	tstw -72(a3)
	jne Lgq_kn5
	movw d5,d2
	addw #-2304,d2
	movl d2,(a1)+
	movl -72(a0),(a5)+
Lgq_kn5:
	tstw -124(a3)
	jne Lgq_kn6
	movw d5,d2
	addw #-3968,d2
	movl d2,(a1)+
	movl -124(a0),(a5)+
Lgq_kn6:
	tstw -132(a3)
	jne Lgq_kn7
	movw d5,d2
	addw #-4224,d2
	movl d2,(a1)+
	movl -132(a0),(a5)+
Lgq_kn7:
	tstl d7
	jmi Lgq_seg
	dbra d1,Lgq_man
	jra Lgq_castle
Lgq_king:
	moveq #0,d0
	tstw 4(a3)
	jne Lgq_kf0
	orb #1,d0
Lgq_kf0:
	tstw -4(a3)
	jne Lgq_kf1
	orb #2,d0
Lgq_kf1:
	tstw 64(a3)
	jne Lgq_kf2
	orb #4,d0
Lgq_kf2:
	tstw -64(a3)
	jne Lgq_kf3
	orb #8,d0
Lgq_kf3:
	tstw 60(a3)
	jne Lgq_kf4
	orb #16,d0
Lgq_kf4:
	tstw -60(a3)
	jne Lgq_kf5
	orb #32,d0
Lgq_kf5:
	tstw 68(a3)
	jne Lgq_kf6
	orb #64,d0
Lgq_kf6:
	tstw -68(a3)
	jne Lgq_kf7
	orb #128,d0
Lgq_kf7:
	tstb d0
	jeq Lgq_kx
	jbsr _king_steps_68k_r
	lea 0(a3,d6),a0
	moveq #0,d2
	lsrb #1,d0
	jcc Lgq_ki0
	movw d5,d2
	addw #128,d2
	movl d2,(a1)+
	movl 4(a0),(a5)+
Lgq_ki0:
	lsrb #1,d0
	jcc Lgq_ki1
	movw d5,d2
	addw #-128,d2
	movl d2,(a1)+
	movl -4(a0),(a5)+
Lgq_ki1:
	lsrb #1,d0
	jcc Lgq_ki2
	movw d5,d2
	addw #2048,d2
	movl d2,(a1)+
	movl 64(a0),(a5)+
Lgq_ki2:
	lsrb #1,d0
	jcc Lgq_ki3
	movw d5,d2
	addw #-2048,d2
	movl d2,(a1)+
	movl -64(a0),(a5)+
Lgq_ki3:
	lsrb #1,d0
	jcc Lgq_ki4
	movw d5,d2
	addw #1920,d2
	movl d2,(a1)+
	movl 60(a0),(a5)+
Lgq_ki4:
	lsrb #1,d0
	jcc Lgq_ki5
	movw d5,d2
	addw #-1920,d2
	movl d2,(a1)+
	movl -60(a0),(a5)+
Lgq_ki5:
	lsrb #1,d0
	jcc Lgq_ki6
	movw d5,d2
	addw #2176,d2
	movl d2,(a1)+
	movl 68(a0),(a5)+
Lgq_ki6:
	lsrb #1,d0
	jcc Lgq_ki7
	movw d5,d2
	addw #-2176,d2
	movl d2,(a1)+
	movl -68(a0),(a5)+
Lgq_ki7:
Lgq_kx:
	tstl d7
	jmi Lgq_seg
	dbra d1,Lgq_man
	jra Lgq_castle
Lgq_pawn:
	lea 0(a3,d6),a0
	movl d5,d2
	tstb 705(a4)
	jne Lgq_black
	moveq #127,d0
	andw d5,d0
	cmpw #96,d0
	jcc Lgq_promo
	tstw 64(a3)
	jne Lgq_next
	addw #2048,d2
	movl d2,(a1)+
	movl 64(a0),(a5)+
	cmpw #32,d0
	jcc Lgq_next
	tstw 128(a3)
	jne Lgq_next
	addl #1050624,d2
	movl d2,(a1)+
	movl 128(a0),(a5)+
	jra Lgq_next
Lgq_black:
	moveq #127,d0
	andw d5,d0
	cmpw #32,d0
	jcs Lgq_promo
	tstw -64(a3)
	jne Lgq_next
	addw #-2048,d2
	movl d2,(a1)+
	movl -64(a0),(a5)+
	cmpw #96,d0
	jcs Lgq_next
	tstw -128(a3)
	jne Lgq_next
	addl #1046528,d2
	movl d2,(a1)+
	movl -128(a0),(a5)+
	jra Lgq_next
Lgq_promo:
	moveq #-1,d0
	jra Lgq_out
Lgq_castle:
	moveq #3,d0
	moveq #6,d6
	tstb 705(a4)
	jeq Lgq_cw
	moveq #12,d0
	moveq #14,d6
Lgq_cw:
	andw 1368(a4),d0
	jeq Lgq_end
	lslw #8,d6
	addw d6,d6
	addl a6,d6
	movl a1,0(a7)
	movl a1,-(a7)
	movl 64(a7),-(a7)
	movl 64(a7),-(a7)
	jbsr _gen_castling
	lea 12(a7),a7
	movl 0(a7),a1
	addw d0,d0
	jeq Lgq_end
	addw d0,d0
	addw d0,a1
	moveq #-1,d7
	moveq #-1,d1
Lgq_seg:
	bclr #31,d7
	movl 0(a7),a0
	movl a1,d2
	subl a0,d2
	jeq Lgq_sx
	lsrl #2,d2
	tstw d7
	jpl Lgq_look
	movl d1,-(a7)
	movl a0,-(a7)
	movl d2,-(a7)
	movl a0,-(a7)
	movl 76(a7),-(a7)
	movl 76(a7),-(a7)
	jbsr _legal_filter_68k
	lea 20(a7),a7
	movl (a7)+,d1
	movl d0,d2
Lgq_look:
	movl 0(a7),a0
	movl a0,a1
	lea 1024(a1),a5
	movl 68(a7),a3
	subqw #1,d2
	jcs Lgq_sx
Lgq_s:
	movl (a0)+,d0
	cmpl (a3),d0
	jeq Lgq_sn
	cmpl 4(a3),d0
	jeq Lgq_sn
	cmpl 8(a3),d0
	jeq Lgq_sn
	cmpl 12(a3),d0
	jeq Lgq_sn
	movl d0,(a1)+
	lsrw #5,d0
	andw #0x1fc,d0
	moveq #0,d3
	movw d0,d3
	addl d6,d3
	movl 0(a4,d3),(a5)+
Lgq_sn:
	dbra d2,Lgq_s
Lgq_sx:
	tstw d1
	jmi Lgq_end
	jeq Lgq_castle
	subqw #1,d1
	jra Lgq_man
Lgq_end:
	movl a1,d0
	subl 64(a7),d0
	asrl #2,d0
Lgq_out:
	addql #8,a7
	moveml (a7)+,#<a2,a3,a4,a5,a6,d2,d3,d4,d5,d6,d7>
	rts
