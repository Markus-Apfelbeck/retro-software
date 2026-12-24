| The network's evaluation for the 68000 (c/net.c); written by m68k/gen/net000.py; do not edit.
| Register entry _net_eval_68k_r (docs/ABI.md): a4 the board, the score back in d0; it changes d0-d3 and a0-a2.
	.text
	.align 1
	.globl _net_eval_68k_r
_net_eval_68k_r:
	tstw 1590(a4)
	jeq _evaluate_hand_68k_r
	moveq #1,d0
	cmpb 1043(a4),d0
	jeq _evaluate_hand_68k_r
	cmpb 1047(a4),d0
	jeq _evaluate_hand_68k_r
	moveml #<d4,d5,d6,d7,a3,a5,a6>,-(a7)
| the place of the board's own ply: does it hold already?
	lea _net_ring,a3
	moveq #0,d6
	movw 1674(a4),d6
	movl d6,d0
	andw #127,d0
	lslw #8,d0
	lea 0(a3,d0),a0
	movl 1572(a4),d1
	movl 1576(a4),d2
	cmpl (a0),d1
	jne Lnt_new
	cmpl 4(a0),d2
	jne Lnt_new
	addql #8,a0
	jra Lnt_out
Lnt_new:
	movl d1,(a0)+
	movl d2,(a0)
| back along the undo records (a5) to a ply whose place holds: d6 that ply, d7 the steps from there
	movw d6,d0
	mulu #60,d0
	lea 1616(a4),a5
	addl d0,a5
	moveq #0,d7
Lnt_back:
	subqw #1,d6
	jmi Lnt_count
	addqw #1,d7
	movl d6,d0
	andw #127,d0
	lslw #8,d0
	lea 0(a3,d0),a6
	movl 24(a5),d1
	cmpl (a6)+,d1
	jne Lnt_older
	movl 28(a5),d1
	cmpl (a6)+,d1
	jeq Lnt_step
Lnt_older:
	cmpw #12,d7
	jeq Lnt_count
	lea -60(a5),a5
	jra Lnt_back
Lnt_count:
	movl a4,-(a7)
	jbsr _net_recount
	addql #4,a7
	moveq #0,d0
	movw 1674(a4),d0
	andw #127,d0
	lslw #8,d0
	lea _net_ring+8,a0
	addl d0,a0
	jra Lnt_out
| one move forward, from the sums at a6: d5 the target square and d4 the other one, each times 4
Lnt_step:
	movl (a5),d3
	jeq Lnt_pass
	moveq #0,d5
	movw d3,d5
	lsrw #5,d5
	andw #508,d5
	moveq #0,d4
	movw d3,d4
	addw d4,d4
	addw d4,d4
	andw #508,d4
	cmpw #1,d7
	jne Lnt_then
	lea 195(a4),a0
	moveq #0,d2
	moveb 0(a0,d5),d2
Lnt_piece:
	movl d2,d1
	andl #114688,d3
	jeq Lnt_rows
	andw #8,d1
	addqw #1,d1
Lnt_rows:
	addw d1,d1
	addw d1,d1
	addw d2,d2
	addw d2,d2
	lea _net_rows,a2
	lea _net_square,a3
	movl 0(a2,d2),a0
	addl 0(a3,d5),a0
	movl 0(a2,d1),a1
	addl 0(a3,d4),a1
	movl 4(a5),d0
	jne Lnt_take
	addqw #1,d6
	movl d6,d0
	andw #127,d0
	lslw #8,d0
	lea _net_ring+8,a3
	addl d0,a3
	moveml (a6)+,#<d0,d1,d2,d3>
	addl (a0)+,d0
	addl (a0)+,d1
	addl (a0)+,d2
	addl (a0)+,d3
	subl (a1)+,d0
	subl (a1)+,d1
	subl (a1)+,d2
	subl (a1)+,d3
	moveml #<d0,d1,d2,d3>,(a3)
	lea 16(a3),a3
	moveml (a6)+,#<d0,d1,d2,d3>
	addl (a0)+,d0
	addl (a0)+,d1
	addl (a0)+,d2
	addl (a0)+,d3
	subl (a1)+,d0
	subl (a1)+,d1
	subl (a1)+,d2
	subl (a1)+,d3
	moveml #<d0,d1,d2,d3>,(a3)
	lea 16(a3),a3
	moveml (a6)+,#<d0,d1,d2,d3>
	addl (a0)+,d0
	addl (a0)+,d1
	addl (a0)+,d2
	addl (a0)+,d3
	subl (a1)+,d0
	subl (a1)+,d1
	subl (a1)+,d2
	subl (a1)+,d3
	moveml #<d0,d1,d2,d3>,(a3)
	lea 16(a3),a3
	moveml (a6)+,#<d0,d1,d2,d3>
	addl (a0)+,d0
	addl (a0)+,d1
	addl (a0)+,d2
	addl (a0)+,d3
	subl (a1)+,d0
	subl (a1)+,d1
	subl (a1)+,d2
	subl (a1)+,d3
	moveml #<d0,d1,d2,d3>,(a3)
	lea 16(a3),a3
	moveml (a6)+,#<d0,d1,d2,d3>
	addl (a0)+,d0
	addl (a0)+,d1
	addl (a0)+,d2
	addl (a0)+,d3
	subl (a1)+,d0
	subl (a1)+,d1
	subl (a1)+,d2
	subl (a1)+,d3
	moveml #<d0,d1,d2,d3>,(a3)
	lea 16(a3),a3
	moveml (a6)+,#<d0,d1,d2,d3>
	addl (a0)+,d0
	addl (a0)+,d1
	addl (a0)+,d2
	addl (a0)+,d3
	subl (a1)+,d0
	subl (a1)+,d1
	subl (a1)+,d2
	subl (a1)+,d3
	moveml #<d0,d1,d2,d3>,(a3)
	lea 16(a3),a3
	moveml (a6)+,#<d0,d1,d2,d3>
	addl (a0)+,d0
	addl (a0)+,d1
	addl (a0)+,d2
	addl (a0)+,d3
	subl (a1)+,d0
	subl (a1)+,d1
	subl (a1)+,d2
	subl (a1)+,d3
	moveml #<d0,d1,d2,d3>,(a3)
	lea 16(a3),a3
	moveml (a6)+,#<d0,d1,d2,d3>
	addl (a0)+,d0
	addl (a0)+,d1
	addl (a0)+,d2
	addl (a0)+,d3
	subl (a1)+,d0
	subl (a1)+,d1
	subl (a1)+,d2
	subl (a1)+,d3
	moveml #<d0,d1,d2,d3>,(a3)
	btst #3,1(a5)
	jne Lnt_castle
Lnt_next:
	subqw #1,d7
	jeq Lnt_last
| the place on the way holds now as well: the next record keeps its key; its sums are the next step's start
Lnt_keep:
	lea 60(a5),a5
	lea -120(a3),a6
	movl 24(a5),(a6)+
	movl 28(a5),(a6)+
	jra Lnt_step
| a capture: the taken piece d0 stood on the target, or behind it en passant
Lnt_take:
	addw d0,d0
	addw d0,d0
	movl 0(a2,d0),a2
	btst #2,1(a5)
	jeq Lnt_tsq
	andw #448,d4
	andw #28,d5
	addw d4,d5
Lnt_tsq:
	addl 0(a3,d5),a2
	addqw #1,d6
	movl d6,d0
	andw #127,d0
	lslw #8,d0
	lea _net_ring+8,a3
	addl d0,a3
	moveml (a6)+,#<d0,d1,d2,d3>
	addl (a0)+,d0
	addl (a0)+,d1
	addl (a0)+,d2
	addl (a0)+,d3
	subl (a1)+,d0
	subl (a1)+,d1
	subl (a1)+,d2
	subl (a1)+,d3
	subl (a2)+,d0
	subl (a2)+,d1
	subl (a2)+,d2
	subl (a2)+,d3
	moveml #<d0,d1,d2,d3>,(a3)
	lea 16(a3),a3
	moveml (a6)+,#<d0,d1,d2,d3>
	addl (a0)+,d0
	addl (a0)+,d1
	addl (a0)+,d2
	addl (a0)+,d3
	subl (a1)+,d0
	subl (a1)+,d1
	subl (a1)+,d2
	subl (a1)+,d3
	subl (a2)+,d0
	subl (a2)+,d1
	subl (a2)+,d2
	subl (a2)+,d3
	moveml #<d0,d1,d2,d3>,(a3)
	lea 16(a3),a3
	moveml (a6)+,#<d0,d1,d2,d3>
	addl (a0)+,d0
	addl (a0)+,d1
	addl (a0)+,d2
	addl (a0)+,d3
	subl (a1)+,d0
	subl (a1)+,d1
	subl (a1)+,d2
	subl (a1)+,d3
	subl (a2)+,d0
	subl (a2)+,d1
	subl (a2)+,d2
	subl (a2)+,d3
	moveml #<d0,d1,d2,d3>,(a3)
	lea 16(a3),a3
	moveml (a6)+,#<d0,d1,d2,d3>
	addl (a0)+,d0
	addl (a0)+,d1
	addl (a0)+,d2
	addl (a0)+,d3
	subl (a1)+,d0
	subl (a1)+,d1
	subl (a1)+,d2
	subl (a1)+,d3
	subl (a2)+,d0
	subl (a2)+,d1
	subl (a2)+,d2
	subl (a2)+,d3
	moveml #<d0,d1,d2,d3>,(a3)
	lea 16(a3),a3
	moveml (a6)+,#<d0,d1,d2,d3>
	addl (a0)+,d0
	addl (a0)+,d1
	addl (a0)+,d2
	addl (a0)+,d3
	subl (a1)+,d0
	subl (a1)+,d1
	subl (a1)+,d2
	subl (a1)+,d3
	subl (a2)+,d0
	subl (a2)+,d1
	subl (a2)+,d2
	subl (a2)+,d3
	moveml #<d0,d1,d2,d3>,(a3)
	lea 16(a3),a3
	moveml (a6)+,#<d0,d1,d2,d3>
	addl (a0)+,d0
	addl (a0)+,d1
	addl (a0)+,d2
	addl (a0)+,d3
	subl (a1)+,d0
	subl (a1)+,d1
	subl (a1)+,d2
	subl (a1)+,d3
	subl (a2)+,d0
	subl (a2)+,d1
	subl (a2)+,d2
	subl (a2)+,d3
	moveml #<d0,d1,d2,d3>,(a3)
	lea 16(a3),a3
	moveml (a6)+,#<d0,d1,d2,d3>
	addl (a0)+,d0
	addl (a0)+,d1
	addl (a0)+,d2
	addl (a0)+,d3
	subl (a1)+,d0
	subl (a1)+,d1
	subl (a1)+,d2
	subl (a1)+,d3
	subl (a2)+,d0
	subl (a2)+,d1
	subl (a2)+,d2
	subl (a2)+,d3
	moveml #<d0,d1,d2,d3>,(a3)
	lea 16(a3),a3
	moveml (a6)+,#<d0,d1,d2,d3>
	addl (a0)+,d0
	addl (a0)+,d1
	addl (a0)+,d2
	addl (a0)+,d3
	subl (a1)+,d0
	subl (a1)+,d1
	subl (a1)+,d2
	subl (a1)+,d3
	subl (a2)+,d0
	subl (a2)+,d1
	subl (a2)+,d2
	subl (a2)+,d3
	moveml #<d0,d1,d2,d3>,(a3)
	subqw #1,d7
	jne Lnt_keep
Lnt_last:
	lea -112(a3),a0
| the output from the sums at a0: the side to move's view first
Lnt_out:
	lea _net_product+32896,a1
	movl #-16711936,d6
	movw _net_out_bias,d1
	tstb 899(a4)
	jne Lnt_black
	movl (a0)+,d0
	movl d0,d2
	andl d6,d0
	eorl d0,d2
	lsll #8,d2
	.word 0xd271,0x0084 | addw -124(a1,d0.w),d1
	swap d0
	.word 0xd271,0x0080 | addw -128(a1,d0.w),d1
	.word 0xd271,0x2086 | addw -122(a1,d2.w),d1
	swap d2
	.word 0xd271,0x2082 | addw -126(a1,d2.w),d1
	movl (a0)+,d0
	movl d0,d2
	andl d6,d0
	eorl d0,d2
	lsll #8,d2
	.word 0xd271,0x008c | addw -116(a1,d0.w),d1
	swap d0
	.word 0xd271,0x0088 | addw -120(a1,d0.w),d1
	.word 0xd271,0x208e | addw -114(a1,d2.w),d1
	swap d2
	.word 0xd271,0x208a | addw -118(a1,d2.w),d1
	movl (a0)+,d0
	movl d0,d2
	andl d6,d0
	eorl d0,d2
	lsll #8,d2
	.word 0xd271,0x0094 | addw -108(a1,d0.w),d1
	swap d0
	.word 0xd271,0x0090 | addw -112(a1,d0.w),d1
	.word 0xd271,0x2096 | addw -106(a1,d2.w),d1
	swap d2
	.word 0xd271,0x2092 | addw -110(a1,d2.w),d1
	movl (a0)+,d0
	movl d0,d2
	andl d6,d0
	eorl d0,d2
	lsll #8,d2
	.word 0xd271,0x009c | addw -100(a1,d0.w),d1
	swap d0
	.word 0xd271,0x0098 | addw -104(a1,d0.w),d1
	.word 0xd271,0x209e | addw -98(a1,d2.w),d1
	swap d2
	.word 0xd271,0x209a | addw -102(a1,d2.w),d1
	movl (a0)+,d0
	movl d0,d2
	andl d6,d0
	eorl d0,d2
	lsll #8,d2
	.word 0xd271,0x00a4 | addw -92(a1,d0.w),d1
	swap d0
	.word 0xd271,0x00a0 | addw -96(a1,d0.w),d1
	.word 0xd271,0x20a6 | addw -90(a1,d2.w),d1
	swap d2
	.word 0xd271,0x20a2 | addw -94(a1,d2.w),d1
	movl (a0)+,d0
	movl d0,d2
	andl d6,d0
	eorl d0,d2
	lsll #8,d2
	.word 0xd271,0x00ac | addw -84(a1,d0.w),d1
	swap d0
	.word 0xd271,0x00a8 | addw -88(a1,d0.w),d1
	.word 0xd271,0x20ae | addw -82(a1,d2.w),d1
	swap d2
	.word 0xd271,0x20aa | addw -86(a1,d2.w),d1
	movl (a0)+,d0
	movl d0,d2
	andl d6,d0
	eorl d0,d2
	lsll #8,d2
	.word 0xd271,0x00b4 | addw -76(a1,d0.w),d1
	swap d0
	.word 0xd271,0x00b0 | addw -80(a1,d0.w),d1
	.word 0xd271,0x20b6 | addw -74(a1,d2.w),d1
	swap d2
	.word 0xd271,0x20b2 | addw -78(a1,d2.w),d1
	movl (a0)+,d0
	movl d0,d2
	andl d6,d0
	eorl d0,d2
	lsll #8,d2
	.word 0xd271,0x00bc | addw -68(a1,d0.w),d1
	swap d0
	.word 0xd271,0x00b8 | addw -72(a1,d0.w),d1
	.word 0xd271,0x20be | addw -66(a1,d2.w),d1
	swap d2
	.word 0xd271,0x20ba | addw -70(a1,d2.w),d1
	movl (a0)+,d0
	movl d0,d2
	andl d6,d0
	eorl d0,d2
	lsll #8,d2
	.word 0xd271,0x00c4 | addw -60(a1,d0.w),d1
	swap d0
	.word 0xd271,0x00c0 | addw -64(a1,d0.w),d1
	.word 0xd271,0x20c6 | addw -58(a1,d2.w),d1
	swap d2
	.word 0xd271,0x20c2 | addw -62(a1,d2.w),d1
	movl (a0)+,d0
	movl d0,d2
	andl d6,d0
	eorl d0,d2
	lsll #8,d2
	.word 0xd271,0x00cc | addw -52(a1,d0.w),d1
	swap d0
	.word 0xd271,0x00c8 | addw -56(a1,d0.w),d1
	.word 0xd271,0x20ce | addw -50(a1,d2.w),d1
	swap d2
	.word 0xd271,0x20ca | addw -54(a1,d2.w),d1
	movl (a0)+,d0
	movl d0,d2
	andl d6,d0
	eorl d0,d2
	lsll #8,d2
	.word 0xd271,0x00d4 | addw -44(a1,d0.w),d1
	swap d0
	.word 0xd271,0x00d0 | addw -48(a1,d0.w),d1
	.word 0xd271,0x20d6 | addw -42(a1,d2.w),d1
	swap d2
	.word 0xd271,0x20d2 | addw -46(a1,d2.w),d1
	movl (a0)+,d0
	movl d0,d2
	andl d6,d0
	eorl d0,d2
	lsll #8,d2
	.word 0xd271,0x00dc | addw -36(a1,d0.w),d1
	swap d0
	.word 0xd271,0x00d8 | addw -40(a1,d0.w),d1
	.word 0xd271,0x20de | addw -34(a1,d2.w),d1
	swap d2
	.word 0xd271,0x20da | addw -38(a1,d2.w),d1
	movl (a0)+,d0
	movl d0,d2
	andl d6,d0
	eorl d0,d2
	lsll #8,d2
	.word 0xd271,0x00e4 | addw -28(a1,d0.w),d1
	swap d0
	.word 0xd271,0x00e0 | addw -32(a1,d0.w),d1
	.word 0xd271,0x20e6 | addw -26(a1,d2.w),d1
	swap d2
	.word 0xd271,0x20e2 | addw -30(a1,d2.w),d1
	movl (a0)+,d0
	movl d0,d2
	andl d6,d0
	eorl d0,d2
	lsll #8,d2
	.word 0xd271,0x00ec | addw -20(a1,d0.w),d1
	swap d0
	.word 0xd271,0x00e8 | addw -24(a1,d0.w),d1
	.word 0xd271,0x20ee | addw -18(a1,d2.w),d1
	swap d2
	.word 0xd271,0x20ea | addw -22(a1,d2.w),d1
	movl (a0)+,d0
	movl d0,d2
	andl d6,d0
	eorl d0,d2
	lsll #8,d2
	.word 0xd271,0x00f4 | addw -12(a1,d0.w),d1
	swap d0
	.word 0xd271,0x00f0 | addw -16(a1,d0.w),d1
	.word 0xd271,0x20f6 | addw -10(a1,d2.w),d1
	swap d2
	.word 0xd271,0x20f2 | addw -14(a1,d2.w),d1
	movl (a0)+,d0
	movl d0,d2
	andl d6,d0
	eorl d0,d2
	lsll #8,d2
	.word 0xd271,0x00fc | addw -4(a1,d0.w),d1
	swap d0
	.word 0xd271,0x00f8 | addw -8(a1,d0.w),d1
	.word 0xd271,0x20fe | addw -2(a1,d2.w),d1
	swap d2
	.word 0xd271,0x20fa | addw -6(a1,d2.w),d1
	movl (a0)+,d0
	movl d0,d2
	andl d6,d0
	eorl d0,d2
	lsll #8,d2
	.word 0xd271,0x0004 | addw 4(a1,d0.w),d1
	swap d0
	.word 0xd271,0x0000 | addw 0(a1,d0.w),d1
	.word 0xd271,0x2006 | addw 6(a1,d2.w),d1
	swap d2
	.word 0xd271,0x2002 | addw 2(a1,d2.w),d1
	movl (a0)+,d0
	movl d0,d2
	andl d6,d0
	eorl d0,d2
	lsll #8,d2
	.word 0xd271,0x000c | addw 12(a1,d0.w),d1
	swap d0
	.word 0xd271,0x0008 | addw 8(a1,d0.w),d1
	.word 0xd271,0x200e | addw 14(a1,d2.w),d1
	swap d2
	.word 0xd271,0x200a | addw 10(a1,d2.w),d1
	movl (a0)+,d0
	movl d0,d2
	andl d6,d0
	eorl d0,d2
	lsll #8,d2
	.word 0xd271,0x0014 | addw 20(a1,d0.w),d1
	swap d0
	.word 0xd271,0x0010 | addw 16(a1,d0.w),d1
	.word 0xd271,0x2016 | addw 22(a1,d2.w),d1
	swap d2
	.word 0xd271,0x2012 | addw 18(a1,d2.w),d1
	movl (a0)+,d0
	movl d0,d2
	andl d6,d0
	eorl d0,d2
	lsll #8,d2
	.word 0xd271,0x001c | addw 28(a1,d0.w),d1
	swap d0
	.word 0xd271,0x0018 | addw 24(a1,d0.w),d1
	.word 0xd271,0x201e | addw 30(a1,d2.w),d1
	swap d2
	.word 0xd271,0x201a | addw 26(a1,d2.w),d1
	movl (a0)+,d0
	movl d0,d2
	andl d6,d0
	eorl d0,d2
	lsll #8,d2
	.word 0xd271,0x0024 | addw 36(a1,d0.w),d1
	swap d0
	.word 0xd271,0x0020 | addw 32(a1,d0.w),d1
	.word 0xd271,0x2026 | addw 38(a1,d2.w),d1
	swap d2
	.word 0xd271,0x2022 | addw 34(a1,d2.w),d1
	movl (a0)+,d0
	movl d0,d2
	andl d6,d0
	eorl d0,d2
	lsll #8,d2
	.word 0xd271,0x002c | addw 44(a1,d0.w),d1
	swap d0
	.word 0xd271,0x0028 | addw 40(a1,d0.w),d1
	.word 0xd271,0x202e | addw 46(a1,d2.w),d1
	swap d2
	.word 0xd271,0x202a | addw 42(a1,d2.w),d1
	movl (a0)+,d0
	movl d0,d2
	andl d6,d0
	eorl d0,d2
	lsll #8,d2
	.word 0xd271,0x0034 | addw 52(a1,d0.w),d1
	swap d0
	.word 0xd271,0x0030 | addw 48(a1,d0.w),d1
	.word 0xd271,0x2036 | addw 54(a1,d2.w),d1
	swap d2
	.word 0xd271,0x2032 | addw 50(a1,d2.w),d1
	movl (a0)+,d0
	movl d0,d2
	andl d6,d0
	eorl d0,d2
	lsll #8,d2
	.word 0xd271,0x003c | addw 60(a1,d0.w),d1
	swap d0
	.word 0xd271,0x0038 | addw 56(a1,d0.w),d1
	.word 0xd271,0x203e | addw 62(a1,d2.w),d1
	swap d2
	.word 0xd271,0x203a | addw 58(a1,d2.w),d1
	movl (a0)+,d0
	movl d0,d2
	andl d6,d0
	eorl d0,d2
	lsll #8,d2
	.word 0xd271,0x0044 | addw 68(a1,d0.w),d1
	swap d0
	.word 0xd271,0x0040 | addw 64(a1,d0.w),d1
	.word 0xd271,0x2046 | addw 70(a1,d2.w),d1
	swap d2
	.word 0xd271,0x2042 | addw 66(a1,d2.w),d1
	movl (a0)+,d0
	movl d0,d2
	andl d6,d0
	eorl d0,d2
	lsll #8,d2
	.word 0xd271,0x004c | addw 76(a1,d0.w),d1
	swap d0
	.word 0xd271,0x0048 | addw 72(a1,d0.w),d1
	.word 0xd271,0x204e | addw 78(a1,d2.w),d1
	swap d2
	.word 0xd271,0x204a | addw 74(a1,d2.w),d1
	movl (a0)+,d0
	movl d0,d2
	andl d6,d0
	eorl d0,d2
	lsll #8,d2
	.word 0xd271,0x0054 | addw 84(a1,d0.w),d1
	swap d0
	.word 0xd271,0x0050 | addw 80(a1,d0.w),d1
	.word 0xd271,0x2056 | addw 86(a1,d2.w),d1
	swap d2
	.word 0xd271,0x2052 | addw 82(a1,d2.w),d1
	movl (a0)+,d0
	movl d0,d2
	andl d6,d0
	eorl d0,d2
	lsll #8,d2
	.word 0xd271,0x005c | addw 92(a1,d0.w),d1
	swap d0
	.word 0xd271,0x0058 | addw 88(a1,d0.w),d1
	.word 0xd271,0x205e | addw 94(a1,d2.w),d1
	swap d2
	.word 0xd271,0x205a | addw 90(a1,d2.w),d1
	movl (a0)+,d0
	movl d0,d2
	andl d6,d0
	eorl d0,d2
	lsll #8,d2
	.word 0xd271,0x0064 | addw 100(a1,d0.w),d1
	swap d0
	.word 0xd271,0x0060 | addw 96(a1,d0.w),d1
	.word 0xd271,0x2066 | addw 102(a1,d2.w),d1
	swap d2
	.word 0xd271,0x2062 | addw 98(a1,d2.w),d1
	movl (a0)+,d0
	movl d0,d2
	andl d6,d0
	eorl d0,d2
	lsll #8,d2
	.word 0xd271,0x006c | addw 108(a1,d0.w),d1
	swap d0
	.word 0xd271,0x0068 | addw 104(a1,d0.w),d1
	.word 0xd271,0x206e | addw 110(a1,d2.w),d1
	swap d2
	.word 0xd271,0x206a | addw 106(a1,d2.w),d1
	movl (a0)+,d0
	movl d0,d2
	andl d6,d0
	eorl d0,d2
	lsll #8,d2
	.word 0xd271,0x0074 | addw 116(a1,d0.w),d1
	swap d0
	.word 0xd271,0x0070 | addw 112(a1,d0.w),d1
	.word 0xd271,0x2076 | addw 118(a1,d2.w),d1
	swap d2
	.word 0xd271,0x2072 | addw 114(a1,d2.w),d1
	movl (a0)+,d0
	movl d0,d2
	andl d6,d0
	eorl d0,d2
	lsll #8,d2
	.word 0xd271,0x007c | addw 124(a1,d0.w),d1
	swap d0
	.word 0xd271,0x0078 | addw 120(a1,d0.w),d1
	.word 0xd271,0x207e | addw 126(a1,d2.w),d1
	swap d2
	.word 0xd271,0x207a | addw 122(a1,d2.w),d1
Lnt_done:
	asrw #3,d1
	movw d1,d0
	extl d0
	moveml (a7)+,#<d4,d5,d6,d7,a3,a5,a6>
	rts
Lnt_black:
	lea 64(a0),a0
	movl (a0)+,d0
	movl d0,d2
	andl d6,d0
	eorl d0,d2
	lsll #8,d2
	.word 0xd271,0x0084 | addw -124(a1,d0.w),d1
	swap d0
	.word 0xd271,0x0080 | addw -128(a1,d0.w),d1
	.word 0xd271,0x2086 | addw -122(a1,d2.w),d1
	swap d2
	.word 0xd271,0x2082 | addw -126(a1,d2.w),d1
	movl (a0)+,d0
	movl d0,d2
	andl d6,d0
	eorl d0,d2
	lsll #8,d2
	.word 0xd271,0x008c | addw -116(a1,d0.w),d1
	swap d0
	.word 0xd271,0x0088 | addw -120(a1,d0.w),d1
	.word 0xd271,0x208e | addw -114(a1,d2.w),d1
	swap d2
	.word 0xd271,0x208a | addw -118(a1,d2.w),d1
	movl (a0)+,d0
	movl d0,d2
	andl d6,d0
	eorl d0,d2
	lsll #8,d2
	.word 0xd271,0x0094 | addw -108(a1,d0.w),d1
	swap d0
	.word 0xd271,0x0090 | addw -112(a1,d0.w),d1
	.word 0xd271,0x2096 | addw -106(a1,d2.w),d1
	swap d2
	.word 0xd271,0x2092 | addw -110(a1,d2.w),d1
	movl (a0)+,d0
	movl d0,d2
	andl d6,d0
	eorl d0,d2
	lsll #8,d2
	.word 0xd271,0x009c | addw -100(a1,d0.w),d1
	swap d0
	.word 0xd271,0x0098 | addw -104(a1,d0.w),d1
	.word 0xd271,0x209e | addw -98(a1,d2.w),d1
	swap d2
	.word 0xd271,0x209a | addw -102(a1,d2.w),d1
	movl (a0)+,d0
	movl d0,d2
	andl d6,d0
	eorl d0,d2
	lsll #8,d2
	.word 0xd271,0x00a4 | addw -92(a1,d0.w),d1
	swap d0
	.word 0xd271,0x00a0 | addw -96(a1,d0.w),d1
	.word 0xd271,0x20a6 | addw -90(a1,d2.w),d1
	swap d2
	.word 0xd271,0x20a2 | addw -94(a1,d2.w),d1
	movl (a0)+,d0
	movl d0,d2
	andl d6,d0
	eorl d0,d2
	lsll #8,d2
	.word 0xd271,0x00ac | addw -84(a1,d0.w),d1
	swap d0
	.word 0xd271,0x00a8 | addw -88(a1,d0.w),d1
	.word 0xd271,0x20ae | addw -82(a1,d2.w),d1
	swap d2
	.word 0xd271,0x20aa | addw -86(a1,d2.w),d1
	movl (a0)+,d0
	movl d0,d2
	andl d6,d0
	eorl d0,d2
	lsll #8,d2
	.word 0xd271,0x00b4 | addw -76(a1,d0.w),d1
	swap d0
	.word 0xd271,0x00b0 | addw -80(a1,d0.w),d1
	.word 0xd271,0x20b6 | addw -74(a1,d2.w),d1
	swap d2
	.word 0xd271,0x20b2 | addw -78(a1,d2.w),d1
	movl (a0)+,d0
	movl d0,d2
	andl d6,d0
	eorl d0,d2
	lsll #8,d2
	.word 0xd271,0x00bc | addw -68(a1,d0.w),d1
	swap d0
	.word 0xd271,0x00b8 | addw -72(a1,d0.w),d1
	.word 0xd271,0x20be | addw -66(a1,d2.w),d1
	swap d2
	.word 0xd271,0x20ba | addw -70(a1,d2.w),d1
	movl (a0)+,d0
	movl d0,d2
	andl d6,d0
	eorl d0,d2
	lsll #8,d2
	.word 0xd271,0x00c4 | addw -60(a1,d0.w),d1
	swap d0
	.word 0xd271,0x00c0 | addw -64(a1,d0.w),d1
	.word 0xd271,0x20c6 | addw -58(a1,d2.w),d1
	swap d2
	.word 0xd271,0x20c2 | addw -62(a1,d2.w),d1
	movl (a0)+,d0
	movl d0,d2
	andl d6,d0
	eorl d0,d2
	lsll #8,d2
	.word 0xd271,0x00cc | addw -52(a1,d0.w),d1
	swap d0
	.word 0xd271,0x00c8 | addw -56(a1,d0.w),d1
	.word 0xd271,0x20ce | addw -50(a1,d2.w),d1
	swap d2
	.word 0xd271,0x20ca | addw -54(a1,d2.w),d1
	movl (a0)+,d0
	movl d0,d2
	andl d6,d0
	eorl d0,d2
	lsll #8,d2
	.word 0xd271,0x00d4 | addw -44(a1,d0.w),d1
	swap d0
	.word 0xd271,0x00d0 | addw -48(a1,d0.w),d1
	.word 0xd271,0x20d6 | addw -42(a1,d2.w),d1
	swap d2
	.word 0xd271,0x20d2 | addw -46(a1,d2.w),d1
	movl (a0)+,d0
	movl d0,d2
	andl d6,d0
	eorl d0,d2
	lsll #8,d2
	.word 0xd271,0x00dc | addw -36(a1,d0.w),d1
	swap d0
	.word 0xd271,0x00d8 | addw -40(a1,d0.w),d1
	.word 0xd271,0x20de | addw -34(a1,d2.w),d1
	swap d2
	.word 0xd271,0x20da | addw -38(a1,d2.w),d1
	movl (a0)+,d0
	movl d0,d2
	andl d6,d0
	eorl d0,d2
	lsll #8,d2
	.word 0xd271,0x00e4 | addw -28(a1,d0.w),d1
	swap d0
	.word 0xd271,0x00e0 | addw -32(a1,d0.w),d1
	.word 0xd271,0x20e6 | addw -26(a1,d2.w),d1
	swap d2
	.word 0xd271,0x20e2 | addw -30(a1,d2.w),d1
	movl (a0)+,d0
	movl d0,d2
	andl d6,d0
	eorl d0,d2
	lsll #8,d2
	.word 0xd271,0x00ec | addw -20(a1,d0.w),d1
	swap d0
	.word 0xd271,0x00e8 | addw -24(a1,d0.w),d1
	.word 0xd271,0x20ee | addw -18(a1,d2.w),d1
	swap d2
	.word 0xd271,0x20ea | addw -22(a1,d2.w),d1
	movl (a0)+,d0
	movl d0,d2
	andl d6,d0
	eorl d0,d2
	lsll #8,d2
	.word 0xd271,0x00f4 | addw -12(a1,d0.w),d1
	swap d0
	.word 0xd271,0x00f0 | addw -16(a1,d0.w),d1
	.word 0xd271,0x20f6 | addw -10(a1,d2.w),d1
	swap d2
	.word 0xd271,0x20f2 | addw -14(a1,d2.w),d1
	movl (a0)+,d0
	movl d0,d2
	andl d6,d0
	eorl d0,d2
	lsll #8,d2
	.word 0xd271,0x00fc | addw -4(a1,d0.w),d1
	swap d0
	.word 0xd271,0x00f8 | addw -8(a1,d0.w),d1
	.word 0xd271,0x20fe | addw -2(a1,d2.w),d1
	swap d2
	.word 0xd271,0x20fa | addw -6(a1,d2.w),d1
	lea -128(a0),a0
	movl (a0)+,d0
	movl d0,d2
	andl d6,d0
	eorl d0,d2
	lsll #8,d2
	.word 0xd271,0x0004 | addw 4(a1,d0.w),d1
	swap d0
	.word 0xd271,0x0000 | addw 0(a1,d0.w),d1
	.word 0xd271,0x2006 | addw 6(a1,d2.w),d1
	swap d2
	.word 0xd271,0x2002 | addw 2(a1,d2.w),d1
	movl (a0)+,d0
	movl d0,d2
	andl d6,d0
	eorl d0,d2
	lsll #8,d2
	.word 0xd271,0x000c | addw 12(a1,d0.w),d1
	swap d0
	.word 0xd271,0x0008 | addw 8(a1,d0.w),d1
	.word 0xd271,0x200e | addw 14(a1,d2.w),d1
	swap d2
	.word 0xd271,0x200a | addw 10(a1,d2.w),d1
	movl (a0)+,d0
	movl d0,d2
	andl d6,d0
	eorl d0,d2
	lsll #8,d2
	.word 0xd271,0x0014 | addw 20(a1,d0.w),d1
	swap d0
	.word 0xd271,0x0010 | addw 16(a1,d0.w),d1
	.word 0xd271,0x2016 | addw 22(a1,d2.w),d1
	swap d2
	.word 0xd271,0x2012 | addw 18(a1,d2.w),d1
	movl (a0)+,d0
	movl d0,d2
	andl d6,d0
	eorl d0,d2
	lsll #8,d2
	.word 0xd271,0x001c | addw 28(a1,d0.w),d1
	swap d0
	.word 0xd271,0x0018 | addw 24(a1,d0.w),d1
	.word 0xd271,0x201e | addw 30(a1,d2.w),d1
	swap d2
	.word 0xd271,0x201a | addw 26(a1,d2.w),d1
	movl (a0)+,d0
	movl d0,d2
	andl d6,d0
	eorl d0,d2
	lsll #8,d2
	.word 0xd271,0x0024 | addw 36(a1,d0.w),d1
	swap d0
	.word 0xd271,0x0020 | addw 32(a1,d0.w),d1
	.word 0xd271,0x2026 | addw 38(a1,d2.w),d1
	swap d2
	.word 0xd271,0x2022 | addw 34(a1,d2.w),d1
	movl (a0)+,d0
	movl d0,d2
	andl d6,d0
	eorl d0,d2
	lsll #8,d2
	.word 0xd271,0x002c | addw 44(a1,d0.w),d1
	swap d0
	.word 0xd271,0x0028 | addw 40(a1,d0.w),d1
	.word 0xd271,0x202e | addw 46(a1,d2.w),d1
	swap d2
	.word 0xd271,0x202a | addw 42(a1,d2.w),d1
	movl (a0)+,d0
	movl d0,d2
	andl d6,d0
	eorl d0,d2
	lsll #8,d2
	.word 0xd271,0x0034 | addw 52(a1,d0.w),d1
	swap d0
	.word 0xd271,0x0030 | addw 48(a1,d0.w),d1
	.word 0xd271,0x2036 | addw 54(a1,d2.w),d1
	swap d2
	.word 0xd271,0x2032 | addw 50(a1,d2.w),d1
	movl (a0)+,d0
	movl d0,d2
	andl d6,d0
	eorl d0,d2
	lsll #8,d2
	.word 0xd271,0x003c | addw 60(a1,d0.w),d1
	swap d0
	.word 0xd271,0x0038 | addw 56(a1,d0.w),d1
	.word 0xd271,0x203e | addw 62(a1,d2.w),d1
	swap d2
	.word 0xd271,0x203a | addw 58(a1,d2.w),d1
	movl (a0)+,d0
	movl d0,d2
	andl d6,d0
	eorl d0,d2
	lsll #8,d2
	.word 0xd271,0x0044 | addw 68(a1,d0.w),d1
	swap d0
	.word 0xd271,0x0040 | addw 64(a1,d0.w),d1
	.word 0xd271,0x2046 | addw 70(a1,d2.w),d1
	swap d2
	.word 0xd271,0x2042 | addw 66(a1,d2.w),d1
	movl (a0)+,d0
	movl d0,d2
	andl d6,d0
	eorl d0,d2
	lsll #8,d2
	.word 0xd271,0x004c | addw 76(a1,d0.w),d1
	swap d0
	.word 0xd271,0x0048 | addw 72(a1,d0.w),d1
	.word 0xd271,0x204e | addw 78(a1,d2.w),d1
	swap d2
	.word 0xd271,0x204a | addw 74(a1,d2.w),d1
	movl (a0)+,d0
	movl d0,d2
	andl d6,d0
	eorl d0,d2
	lsll #8,d2
	.word 0xd271,0x0054 | addw 84(a1,d0.w),d1
	swap d0
	.word 0xd271,0x0050 | addw 80(a1,d0.w),d1
	.word 0xd271,0x2056 | addw 86(a1,d2.w),d1
	swap d2
	.word 0xd271,0x2052 | addw 82(a1,d2.w),d1
	movl (a0)+,d0
	movl d0,d2
	andl d6,d0
	eorl d0,d2
	lsll #8,d2
	.word 0xd271,0x005c | addw 92(a1,d0.w),d1
	swap d0
	.word 0xd271,0x0058 | addw 88(a1,d0.w),d1
	.word 0xd271,0x205e | addw 94(a1,d2.w),d1
	swap d2
	.word 0xd271,0x205a | addw 90(a1,d2.w),d1
	movl (a0)+,d0
	movl d0,d2
	andl d6,d0
	eorl d0,d2
	lsll #8,d2
	.word 0xd271,0x0064 | addw 100(a1,d0.w),d1
	swap d0
	.word 0xd271,0x0060 | addw 96(a1,d0.w),d1
	.word 0xd271,0x2066 | addw 102(a1,d2.w),d1
	swap d2
	.word 0xd271,0x2062 | addw 98(a1,d2.w),d1
	movl (a0)+,d0
	movl d0,d2
	andl d6,d0
	eorl d0,d2
	lsll #8,d2
	.word 0xd271,0x006c | addw 108(a1,d0.w),d1
	swap d0
	.word 0xd271,0x0068 | addw 104(a1,d0.w),d1
	.word 0xd271,0x206e | addw 110(a1,d2.w),d1
	swap d2
	.word 0xd271,0x206a | addw 106(a1,d2.w),d1
	movl (a0)+,d0
	movl d0,d2
	andl d6,d0
	eorl d0,d2
	lsll #8,d2
	.word 0xd271,0x0074 | addw 116(a1,d0.w),d1
	swap d0
	.word 0xd271,0x0070 | addw 112(a1,d0.w),d1
	.word 0xd271,0x2076 | addw 118(a1,d2.w),d1
	swap d2
	.word 0xd271,0x2072 | addw 114(a1,d2.w),d1
	movl (a0)+,d0
	movl d0,d2
	andl d6,d0
	eorl d0,d2
	lsll #8,d2
	.word 0xd271,0x007c | addw 124(a1,d0.w),d1
	swap d0
	.word 0xd271,0x0078 | addw 120(a1,d0.w),d1
	.word 0xd271,0x207e | addw 126(a1,d2.w),d1
	swap d2
	.word 0xd271,0x207a | addw 122(a1,d2.w),d1
	jra Lnt_done
| a null move: the sums stay
Lnt_pass:
	addqw #1,d6
	movl d6,d0
	andw #127,d0
	lslw #8,d0
	lea _net_ring+8,a3
	addl d0,a3
	movl (a6)+,(a3)+
	movl (a6)+,(a3)+
	movl (a6)+,(a3)+
	movl (a6)+,(a3)+
	movl (a6)+,(a3)+
	movl (a6)+,(a3)+
	movl (a6)+,(a3)+
	movl (a6)+,(a3)+
	movl (a6)+,(a3)+
	movl (a6)+,(a3)+
	movl (a6)+,(a3)+
	movl (a6)+,(a3)+
	movl (a6)+,(a3)+
	movl (a6)+,(a3)+
	movl (a6)+,(a3)+
	movl (a6)+,(a3)+
	movl (a6)+,(a3)+
	movl (a6)+,(a3)+
	movl (a6)+,(a3)+
	movl (a6)+,(a3)+
	movl (a6)+,(a3)+
	movl (a6)+,(a3)+
	movl (a6)+,(a3)+
	movl (a6)+,(a3)+
	movl (a6)+,(a3)+
	movl (a6)+,(a3)+
	movl (a6)+,(a3)+
	movl (a6)+,(a3)+
	movl (a6)+,(a3)+
	movl (a6)+,(a3)+
	movl (a6)+,(a3)+
	movl (a6)+,(a3)+
	lea -16(a3),a3
	jra Lnt_next
| the piece on the target square, several moves ago
Lnt_then:
	movl d5,d0
	lsrw #2,d0
	movl d0,-(a7)
	movl d7,d0
	subql #1,d0
	movl d0,-(a7)
	movl a5,-(a7)
	movl a4,-(a7)
	jbsr _net_piece_then
	lea 16(a7),a7
	movl d0,d2
	jra Lnt_piece
Lnt_castle:
	movl (a5),-(a7)
	movl d6,-(a7)
	jbsr _net_castle
	addql #8,a7
	jra Lnt_next
