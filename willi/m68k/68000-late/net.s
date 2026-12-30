| The network's evaluation for the 68000 (c/net.c); written by m68k/gen/net000.py; do not edit.
| Register entry _net_eval_68k_r (docs/ABI.md): a4 the board, the score back in d0; it changes d0-d3 and a0-a2.
	.text
	.align 1
	.globl _net_eval_68k_r
_net_eval_68k_r:
| was the position evaluated not long ago? (net_memo in c/net.c: 6,144 places of 6 bytes, the upper key and the value)
	movw 1574(a4),d0
	movw d0,d1
	andw #0x1ffe,d0
	andw #0x6000,d1
	jne Lnt_mp
	andw #0x0ffe,d0
	addw #0x2000,d0
Lnt_mp:
	lea _net_memo,a0
	addw d0,a0
	addw d0,d0
	addw d0,a0
	movl 1576(a4),d1
	cmpl (a0)+,d1
	jne Lnt_unknown
	movw (a0),d0
	extl d0
	rts
| net_peek_68k_r: the evaluation after a plain move or capture that has not been made. d0 the move, a0 its place in the memo with
| the key there already, a1 the place of the board's own ply, which holds and is not the last of the ring, a2 the two words of the
| key after the move. The next place gets the sums and the name, as if the move had been made (qsearchtt.s asks whether it may).
	.globl _net_peek_68k_r
_net_peek_68k_r:
	moveml #<a0,d4,d5,d6,d7,a3,a5,a6>,-(a7)
	lea 8(a1),a6
	lea 256(a1),a3
	movl (a2)+,(a3)+
	movl (a2),(a3)+
	lea 194(a4),a5
	moveq #0,d5
	movw d0,d5
	lsrw #5,d5
	andw #508,d5
	moveq #127,d4
	andw d0,d4
	addw d4,d4
	addw d4,d4
	moveq #0,d7
	movw 0(a5,d5),d7
	moveq #0,d1
	movw 0(a5,d4),d1
	addw d1,d1
	addw d1,d1
	lea _net_rows,a2
	lea _net_square,a5
	movw 2(a2,d1),d2
	movw d2,d3
	addw 2(a5,d5),d2
	addw 2(a5,d4),d3
	movw d2,a0
	addl #_net_in+24576,a0
	movw d3,a1
	addl #_net_in+24576,a1
	movw d7,d0
	jeq Lnt_pk1
	addw d7,d7
	addw d7,d7
	movw 2(a2,d7),d7
	addw 2(a5,d5),d7
	movw d7,d5
	movw d5,a2
	addl #_net_in+24576,a2
Lnt_pk1:
	lea _net_product+32896,a5
	moveq #0,d7
	tstb 899(a4)
	jne Lnt_pk2
	lea 128(a5),a5
	movl #-8323328,d7
Lnt_pk2:
	movw _net_out_bias,d1
	clrw -(a7)
	movl #0x80808080,d6
	tstw d0
	jeq Lnt_pass_on
	jra Lnt_takes_on
Lnt_go:
	jra Lnt_slow
Lnt_hand_on:
	moveml (a7)+,#<a0,d4,d5,d6,d7,a3,a5,a6>
	jra Lnt_left
Lnt_unknown:
	movl d1,-(a0)
	moveml #<a0,d4,d5,d6,d7,a3,a5,a6>,-(a7)
| the usual case: one plain move after a place that holds. a5 its undo record, a6 the place before, d6 our own. A place holds
| only a position that the network judges, in a search with it (Lnt_new, Lnt_nameless, net_prepare()); only a capture can end
| that. The upper key alone is compared, as in the memo. Every 32nd ply, whose place before is the last one, goes the slow way.
	movb 1675(a4),-(a7)
	movw (a7)+,d0
	andw #7936,d0
	jeq Lnt_go
	lea _net_ring,a0
	addw d0,a0
	lea -256(a0),a6
	movl a4,a5
	addl 1608(a4),a5
	lea -60(a5),a5
	movl 28(a5),d0
	cmpl 4(a6),d0
	jne Lnt_go
	addql #8,a6
	movl (a5),d3
	jeq Lnt_go
	movl d3,d1
	andl #638976,d1
	jne Lnt_go
	movl 4(a5),d7
	jeq Lnt_same
	tstw 1590(a4)
	jeq Lnt_hand_on
	moveq #1,d0
	cmpb 1043(a4),d0
	jeq Lnt_hand_on
	cmpb 1047(a4),d0
	jeq Lnt_hand_on
Lnt_same:
	movl 1572(a4),(a0)+
	movl 1576(a4),(a0)+
	movl a0,d6
	moveq #0,d5
	movw d3,d5
	lsrw #5,d5
	andw #508,d5
	moveq #0,d4
	movw d3,d4
	addw d4,d4
	addw d4,d4
	andw #508,d4
	lea 195(a4),a0
	moveq #0,d2
	moveb 0(a0,d5),d2
	addw d2,d2
	addw d2,d2
	lea _net_rows,a2
	lea _net_square,a3
	movw 2(a2,d2),d2
	movw d2,d3
	addw 2(a3,d5),d2
	addw 2(a3,d4),d3
	movw d2,a0
	addl #_net_in+24576,a0
	movw d3,a1
	addl #_net_in+24576,a1
	movl d7,d0
	jne Lnt_ftake
	movl d6,a3
	jra Lnt_plain
Lnt_ftake:
	addw d0,d0
	addw d0,d0
	movw 2(a2,d0),d0
	btst #2,1(a5)
	jeq Lnt_tsq159
	andw #448,d4
	andw #28,d5
	addw d4,d5
Lnt_tsq159:
	addw 2(a3,d5),d0
	movw d0,d5
	movw d5,a2
	addl #_net_in+24576,a2
	movl d6,a3
	jra Lnt_capture
Lnt_slow:
| the place of the board's own ply: does it hold already?
	lea _net_ring,a3
	moveq #0,d6
	movw 1674(a4),d6
	movl d6,d0
	andw #31,d0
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
	tstb _eval_net
	jmi Lnt_hand_on
	tstw 1590(a4)
	jeq Lnt_hand_on
	moveq #1,d0
	cmpb 1043(a4),d0
	jeq Lnt_hand_on
	cmpb 1047(a4),d0
	jeq Lnt_hand_on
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
	andw #31,d0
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
	andw #31,d0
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
	movw 2(a2,d2),d2
	addw 2(a3,d5),d2
	movw 2(a2,d1),d3
	addw 2(a3,d4),d3
	movw d2,a0
	addl #_net_in+24576,a0
	movw d3,a1
	addl #_net_in+24576,a1
	cmpw #1,d7
	jne Lnt_walk
	btst #3,1(a5)
	jne Lnt_walk
	movl 4(a5),d0
	jne Lnt_take
	addqw #1,d6
	movl d6,d0
	andw #31,d0
	lslw #8,d0
	lea _net_ring+8,a3
	addl d0,a3
Lnt_plain:
	lea _net_product+32896,a5
	moveq #0,d7
	tstb 899(a4)
	jeq Lnt_white287
	lea 128(a5),a5
	movl #-8323328,d7
Lnt_white287:
	movw _net_out_bias,d1
	clrw -(a7)
	movl #0x80808080,d6
Lnt_pass_on:
	movl (a6)+,d0
	addl (a0)+,d0
	subl (a1)+,d0
	movl d0,(a3)+
	movl d0,d4
	andl d6,d4
	jeq Lnt_quiet302
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x4086 | addw -122(a5,d4.w),d1
	.word 0xd275,0x0084 | addw -124(a5,d0.w),d1
	swap d0
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x4082 | addw -126(a5,d4.w),d1
	.word 0xd275,0x0080 | addw -128(a5,d0.w),d1
Lnt_quiet302:
	movl (a6)+,d0
	addl (a0)+,d0
	subl (a1)+,d0
	movl d0,(a3)+
	movl d0,d4
	andl d6,d4
	jeq Lnt_quiet321
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x408e | addw -114(a5,d4.w),d1
	.word 0xd275,0x008c | addw -116(a5,d0.w),d1
	swap d0
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x408a | addw -118(a5,d4.w),d1
	.word 0xd275,0x0088 | addw -120(a5,d0.w),d1
Lnt_quiet321:
	movl (a6)+,d0
	addl (a0)+,d0
	subl (a1)+,d0
	movl d0,(a3)+
	movw d0,d4
	andw d6,d4
	jeq Lnt_quiet340_3
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x4096 | addw -106(a5,d4.w),d1
	.word 0xd275,0x0094 | addw -108(a5,d0.w),d1
Lnt_quiet340_3:
	swap d0
	movw d0,d4
	andw d6,d4
	jeq Lnt_quiet340_1
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x4092 | addw -110(a5,d4.w),d1
	.word 0xd275,0x0090 | addw -112(a5,d0.w),d1
Lnt_quiet340_1:
	movl (a6)+,d0
	addl (a0)+,d0
	subl (a1)+,d0
	movl d0,(a3)+
	movw d0,d4
	andw d6,d4
	jeq Lnt_quiet363_3
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x409e | addw -98(a5,d4.w),d1
	.word 0xd275,0x009c | addw -100(a5,d0.w),d1
Lnt_quiet363_3:
	swap d0
	movw d0,d4
	andw d6,d4
	jeq Lnt_quiet363_1
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x409a | addw -102(a5,d4.w),d1
	.word 0xd275,0x0098 | addw -104(a5,d0.w),d1
Lnt_quiet363_1:
	movl (a6)+,d0
	addl (a0)+,d0
	subl (a1)+,d0
	movl d0,(a3)+
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x40a6 | addw -90(a5,d4.w),d1
	.word 0xd275,0x00a4 | addw -92(a5,d0.w),d1
	swap d0
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x40a2 | addw -94(a5,d4.w),d1
	.word 0xd275,0x00a0 | addw -96(a5,d0.w),d1
	movl (a6)+,d0
	addl (a0)+,d0
	subl (a1)+,d0
	movl d0,(a3)+
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x40ae | addw -82(a5,d4.w),d1
	.word 0xd275,0x00ac | addw -84(a5,d0.w),d1
	swap d0
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x40aa | addw -86(a5,d4.w),d1
	.word 0xd275,0x00a8 | addw -88(a5,d0.w),d1
	movl (a6)+,d0
	addl (a0)+,d0
	subl (a1)+,d0
	movl d0,(a3)+
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x40b6 | addw -74(a5,d4.w),d1
	.word 0xd275,0x00b4 | addw -76(a5,d0.w),d1
	swap d0
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x40b2 | addw -78(a5,d4.w),d1
	.word 0xd275,0x00b0 | addw -80(a5,d0.w),d1
	movl (a6)+,d0
	addl (a0)+,d0
	subl (a1)+,d0
	movl d0,(a3)+
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x40be | addw -66(a5,d4.w),d1
	.word 0xd275,0x00bc | addw -68(a5,d0.w),d1
	swap d0
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x40ba | addw -70(a5,d4.w),d1
	.word 0xd275,0x00b8 | addw -72(a5,d0.w),d1
	movl (a6)+,d0
	addl (a0)+,d0
	subl (a1)+,d0
	movl d0,(a3)+
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x40c6 | addw -58(a5,d4.w),d1
	.word 0xd275,0x00c4 | addw -60(a5,d0.w),d1
	swap d0
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x40c2 | addw -62(a5,d4.w),d1
	.word 0xd275,0x00c0 | addw -64(a5,d0.w),d1
	movl (a6)+,d0
	addl (a0)+,d0
	subl (a1)+,d0
	movl d0,(a3)+
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x40ce | addw -50(a5,d4.w),d1
	.word 0xd275,0x00cc | addw -52(a5,d0.w),d1
	swap d0
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x40ca | addw -54(a5,d4.w),d1
	.word 0xd275,0x00c8 | addw -56(a5,d0.w),d1
	movl (a6)+,d0
	addl (a0)+,d0
	subl (a1)+,d0
	movl d0,(a3)+
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x40d6 | addw -42(a5,d4.w),d1
	.word 0xd275,0x00d4 | addw -44(a5,d0.w),d1
	swap d0
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x40d2 | addw -46(a5,d4.w),d1
	.word 0xd275,0x00d0 | addw -48(a5,d0.w),d1
	movl (a6)+,d0
	addl (a0)+,d0
	subl (a1)+,d0
	movl d0,(a3)+
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x40de | addw -34(a5,d4.w),d1
	.word 0xd275,0x00dc | addw -36(a5,d0.w),d1
	swap d0
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x40da | addw -38(a5,d4.w),d1
	.word 0xd275,0x00d8 | addw -40(a5,d0.w),d1
	movl (a6)+,d0
	addl (a0)+,d0
	subl (a1)+,d0
	movl d0,(a3)+
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x40e6 | addw -26(a5,d4.w),d1
	.word 0xd275,0x00e4 | addw -28(a5,d0.w),d1
	swap d0
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x40e2 | addw -30(a5,d4.w),d1
	.word 0xd275,0x00e0 | addw -32(a5,d0.w),d1
	movl (a6)+,d0
	addl (a0)+,d0
	subl (a1)+,d0
	movl d0,(a3)+
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x40ee | addw -18(a5,d4.w),d1
	.word 0xd275,0x00ec | addw -20(a5,d0.w),d1
	swap d0
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x40ea | addw -22(a5,d4.w),d1
	.word 0xd275,0x00e8 | addw -24(a5,d0.w),d1
	movl (a6)+,d0
	addl (a0)+,d0
	subl (a1)+,d0
	movl d0,(a3)+
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x40f6 | addw -10(a5,d4.w),d1
	.word 0xd275,0x00f4 | addw -12(a5,d0.w),d1
	swap d0
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x40f2 | addw -14(a5,d4.w),d1
	.word 0xd275,0x00f0 | addw -16(a5,d0.w),d1
	movl (a6)+,d0
	addl (a0)+,d0
	subl (a1)+,d0
	movl d0,(a3)+
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x40fe | addw -2(a5,d4.w),d1
	.word 0xd275,0x00fc | addw -4(a5,d0.w),d1
	swap d0
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x40fa | addw -6(a5,d4.w),d1
	.word 0xd275,0x00f8 | addw -8(a5,d0.w),d1
	addw d7,a5
	eorw #-512,d2
	movw d2,a0
	addl #_net_in+24576,a0
	eorw #-512,d3
	movw d3,a1
	addl #_net_in+24576,a1
	movl (a6)+,d0
	addl (a0)+,d0
	subl (a1)+,d0
	movl d0,(a3)+
	movl d0,d4
	andl d6,d4
	jeq Lnt_quiet573
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x4006 | addw 6(a5,d4.w),d1
	.word 0xd275,0x0004 | addw 4(a5,d0.w),d1
	swap d0
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x4002 | addw 2(a5,d4.w),d1
	.word 0xd275,0x0000 | addw 0(a5,d0.w),d1
Lnt_quiet573:
	movl (a6)+,d0
	addl (a0)+,d0
	subl (a1)+,d0
	movl d0,(a3)+
	movl d0,d4
	andl d6,d4
	jeq Lnt_quiet592
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x400e | addw 14(a5,d4.w),d1
	.word 0xd275,0x000c | addw 12(a5,d0.w),d1
	swap d0
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x400a | addw 10(a5,d4.w),d1
	.word 0xd275,0x0008 | addw 8(a5,d0.w),d1
Lnt_quiet592:
	movl (a6)+,d0
	addl (a0)+,d0
	subl (a1)+,d0
	movl d0,(a3)+
	movw d0,d4
	andw d6,d4
	jeq Lnt_quiet611_3
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x4016 | addw 22(a5,d4.w),d1
	.word 0xd275,0x0014 | addw 20(a5,d0.w),d1
Lnt_quiet611_3:
	swap d0
	movw d0,d4
	andw d6,d4
	jeq Lnt_quiet611_1
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x4012 | addw 18(a5,d4.w),d1
	.word 0xd275,0x0010 | addw 16(a5,d0.w),d1
Lnt_quiet611_1:
	movl (a6)+,d0
	addl (a0)+,d0
	subl (a1)+,d0
	movl d0,(a3)+
	movw d0,d4
	andw d6,d4
	jeq Lnt_quiet634_3
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x401e | addw 30(a5,d4.w),d1
	.word 0xd275,0x001c | addw 28(a5,d0.w),d1
Lnt_quiet634_3:
	swap d0
	movw d0,d4
	andw d6,d4
	jeq Lnt_quiet634_1
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x401a | addw 26(a5,d4.w),d1
	.word 0xd275,0x0018 | addw 24(a5,d0.w),d1
Lnt_quiet634_1:
	movl (a6)+,d0
	addl (a0)+,d0
	subl (a1)+,d0
	movl d0,(a3)+
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x4026 | addw 38(a5,d4.w),d1
	.word 0xd275,0x0024 | addw 36(a5,d0.w),d1
	swap d0
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x4022 | addw 34(a5,d4.w),d1
	.word 0xd275,0x0020 | addw 32(a5,d0.w),d1
	movl (a6)+,d0
	addl (a0)+,d0
	subl (a1)+,d0
	movl d0,(a3)+
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x402e | addw 46(a5,d4.w),d1
	.word 0xd275,0x002c | addw 44(a5,d0.w),d1
	swap d0
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x402a | addw 42(a5,d4.w),d1
	.word 0xd275,0x0028 | addw 40(a5,d0.w),d1
	movl (a6)+,d0
	addl (a0)+,d0
	subl (a1)+,d0
	movl d0,(a3)+
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x4036 | addw 54(a5,d4.w),d1
	.word 0xd275,0x0034 | addw 52(a5,d0.w),d1
	swap d0
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x4032 | addw 50(a5,d4.w),d1
	.word 0xd275,0x0030 | addw 48(a5,d0.w),d1
	movl (a6)+,d0
	addl (a0)+,d0
	subl (a1)+,d0
	movl d0,(a3)+
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x403e | addw 62(a5,d4.w),d1
	.word 0xd275,0x003c | addw 60(a5,d0.w),d1
	swap d0
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x403a | addw 58(a5,d4.w),d1
	.word 0xd275,0x0038 | addw 56(a5,d0.w),d1
	movl (a6)+,d0
	addl (a0)+,d0
	subl (a1)+,d0
	movl d0,(a3)+
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x4046 | addw 70(a5,d4.w),d1
	.word 0xd275,0x0044 | addw 68(a5,d0.w),d1
	swap d0
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x4042 | addw 66(a5,d4.w),d1
	.word 0xd275,0x0040 | addw 64(a5,d0.w),d1
	movw d1,d0
	addw d0,d0
	jvc Lnt_look730
	jbsr Lnt_wide
Lnt_look730:
	movl (a6)+,d0
	addl (a0)+,d0
	subl (a1)+,d0
	movl d0,(a3)+
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x404e | addw 78(a5,d4.w),d1
	.word 0xd275,0x004c | addw 76(a5,d0.w),d1
	swap d0
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x404a | addw 74(a5,d4.w),d1
	.word 0xd275,0x0048 | addw 72(a5,d0.w),d1
	movl (a6)+,d0
	addl (a0)+,d0
	subl (a1)+,d0
	movl d0,(a3)+
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x4056 | addw 86(a5,d4.w),d1
	.word 0xd275,0x0054 | addw 84(a5,d0.w),d1
	swap d0
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x4052 | addw 82(a5,d4.w),d1
	.word 0xd275,0x0050 | addw 80(a5,d0.w),d1
	movl (a6)+,d0
	addl (a0)+,d0
	subl (a1)+,d0
	movl d0,(a3)+
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x405e | addw 94(a5,d4.w),d1
	.word 0xd275,0x005c | addw 92(a5,d0.w),d1
	swap d0
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x405a | addw 90(a5,d4.w),d1
	.word 0xd275,0x0058 | addw 88(a5,d0.w),d1
	movl (a6)+,d0
	addl (a0)+,d0
	subl (a1)+,d0
	movl d0,(a3)+
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x4066 | addw 102(a5,d4.w),d1
	.word 0xd275,0x0064 | addw 100(a5,d0.w),d1
	swap d0
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x4062 | addw 98(a5,d4.w),d1
	.word 0xd275,0x0060 | addw 96(a5,d0.w),d1
	movl (a6)+,d0
	addl (a0)+,d0
	subl (a1)+,d0
	movl d0,(a3)+
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x406e | addw 110(a5,d4.w),d1
	.word 0xd275,0x006c | addw 108(a5,d0.w),d1
	swap d0
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x406a | addw 106(a5,d4.w),d1
	.word 0xd275,0x0068 | addw 104(a5,d0.w),d1
	movl (a6)+,d0
	addl (a0)+,d0
	subl (a1)+,d0
	movl d0,(a3)+
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x4076 | addw 118(a5,d4.w),d1
	.word 0xd275,0x0074 | addw 116(a5,d0.w),d1
	swap d0
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x4072 | addw 114(a5,d4.w),d1
	.word 0xd275,0x0070 | addw 112(a5,d0.w),d1
	movl (a6)+,d0
	addl (a0)+,d0
	subl (a1)+,d0
	movl d0,(a3)+
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x407e | addw 126(a5,d4.w),d1
	.word 0xd275,0x007c | addw 124(a5,d0.w),d1
	swap d0
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x407a | addw 122(a5,d4.w),d1
	.word 0xd275,0x0078 | addw 120(a5,d0.w),d1
	lea _net_more+32928,a5
	swap d7
	addw d7,a5
	swap d7
	movw d2,a0
	addl #_net_more+32768,a0
	movw d3,a1
	addl #_net_more+32768,a1
	movl (a6)+,d0
	addl (a0)+,d0
	subl (a1)+,d0
	movl d0,(a3)+
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x4006 | addw 6(a5,d4.w),d1
	.word 0xd275,0x0004 | addw 4(a5,d0.w),d1
	swap d0
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x4002 | addw 2(a5,d4.w),d1
	.word 0xd275,0x0000 | addw 0(a5,d0.w),d1
	movl (a6)+,d0
	addl (a0)+,d0
	subl (a1)+,d0
	movl d0,(a3)+
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x400e | addw 14(a5,d4.w),d1
	.word 0xd275,0x000c | addw 12(a5,d0.w),d1
	swap d0
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x400a | addw 10(a5,d4.w),d1
	.word 0xd275,0x0008 | addw 8(a5,d0.w),d1
	movl (a6)+,d0
	addl (a0)+,d0
	subl (a1)+,d0
	movl d0,(a3)+
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x4016 | addw 22(a5,d4.w),d1
	.word 0xd275,0x0014 | addw 20(a5,d0.w),d1
	swap d0
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x4012 | addw 18(a5,d4.w),d1
	.word 0xd275,0x0010 | addw 16(a5,d0.w),d1
	movl (a6)+,d0
	addl (a0)+,d0
	subl (a1)+,d0
	movl d0,(a3)+
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x401e | addw 30(a5,d4.w),d1
	.word 0xd275,0x001c | addw 28(a5,d0.w),d1
	swap d0
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x401a | addw 26(a5,d4.w),d1
	.word 0xd275,0x0018 | addw 24(a5,d0.w),d1
	movl (a6)+,d0
	addl (a0)+,d0
	subl (a1)+,d0
	movl d0,(a3)+
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x4046 | addw 70(a5,d4.w),d1
	.word 0xd275,0x0044 | addw 68(a5,d0.w),d1
	swap d0
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x4042 | addw 66(a5,d4.w),d1
	.word 0xd275,0x0040 | addw 64(a5,d0.w),d1
	movl (a6)+,d0
	addl (a0)+,d0
	subl (a1)+,d0
	movl d0,(a3)+
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x404e | addw 78(a5,d4.w),d1
	.word 0xd275,0x004c | addw 76(a5,d0.w),d1
	swap d0
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x404a | addw 74(a5,d4.w),d1
	.word 0xd275,0x0048 | addw 72(a5,d0.w),d1
	movl (a6)+,d0
	addl (a0)+,d0
	subl (a1)+,d0
	movl d0,(a3)+
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x4056 | addw 86(a5,d4.w),d1
	.word 0xd275,0x0054 | addw 84(a5,d0.w),d1
	swap d0
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x4052 | addw 82(a5,d4.w),d1
	.word 0xd275,0x0050 | addw 80(a5,d0.w),d1
	movl (a6)+,d0
	addl (a0)+,d0
	subl (a1)+,d0
	movl d0,(a3)+
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x405e | addw 94(a5,d4.w),d1
	.word 0xd275,0x005c | addw 92(a5,d0.w),d1
	swap d0
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x405a | addw 90(a5,d4.w),d1
	.word 0xd275,0x0058 | addw 88(a5,d0.w),d1
	subw d7,a5
	eorw #-512,d2
	movw d2,a0
	addl #_net_more+32768,a0
	eorw #-512,d3
	movw d3,a1
	addl #_net_more+32768,a1
	movl (a6)+,d0
	addl (a0)+,d0
	subl (a1)+,d0
	movl d0,(a3)+
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x4086 | addw -122(a5,d4.w),d1
	.word 0xd275,0x0084 | addw -124(a5,d0.w),d1
	swap d0
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x4082 | addw -126(a5,d4.w),d1
	.word 0xd275,0x0080 | addw -128(a5,d0.w),d1
	movl (a6)+,d0
	addl (a0)+,d0
	subl (a1)+,d0
	movl d0,(a3)+
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x408e | addw -114(a5,d4.w),d1
	.word 0xd275,0x008c | addw -116(a5,d0.w),d1
	swap d0
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x408a | addw -118(a5,d4.w),d1
	.word 0xd275,0x0088 | addw -120(a5,d0.w),d1
	movl (a6)+,d0
	addl (a0)+,d0
	subl (a1)+,d0
	movl d0,(a3)+
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x4096 | addw -106(a5,d4.w),d1
	.word 0xd275,0x0094 | addw -108(a5,d0.w),d1
	swap d0
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x4092 | addw -110(a5,d4.w),d1
	.word 0xd275,0x0090 | addw -112(a5,d0.w),d1
	movl (a6)+,d0
	addl (a0)+,d0
	subl (a1)+,d0
	movl d0,(a3)+
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x409e | addw -98(a5,d4.w),d1
	.word 0xd275,0x009c | addw -100(a5,d0.w),d1
	swap d0
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x409a | addw -102(a5,d4.w),d1
	.word 0xd275,0x0098 | addw -104(a5,d0.w),d1
	movl (a6)+,d0
	addl (a0)+,d0
	subl (a1)+,d0
	movl d0,(a3)+
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x40c6 | addw -58(a5,d4.w),d1
	.word 0xd275,0x00c4 | addw -60(a5,d0.w),d1
	swap d0
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x40c2 | addw -62(a5,d4.w),d1
	.word 0xd275,0x00c0 | addw -64(a5,d0.w),d1
	movl (a6)+,d0
	addl (a0)+,d0
	subl (a1)+,d0
	movl d0,(a3)+
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x40ce | addw -50(a5,d4.w),d1
	.word 0xd275,0x00cc | addw -52(a5,d0.w),d1
	swap d0
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x40ca | addw -54(a5,d4.w),d1
	.word 0xd275,0x00c8 | addw -56(a5,d0.w),d1
	movl (a6)+,d0
	addl (a0)+,d0
	subl (a1)+,d0
	movl d0,(a3)+
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x40d6 | addw -42(a5,d4.w),d1
	.word 0xd275,0x00d4 | addw -44(a5,d0.w),d1
	swap d0
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x40d2 | addw -46(a5,d4.w),d1
	.word 0xd275,0x00d0 | addw -48(a5,d0.w),d1
	movl (a6)+,d0
	addl (a0)+,d0
	subl (a1)+,d0
	movl d0,(a3)+
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x40de | addw -34(a5,d4.w),d1
	.word 0xd275,0x00dc | addw -36(a5,d0.w),d1
	swap d0
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x40da | addw -38(a5,d4.w),d1
	.word 0xd275,0x00d8 | addw -40(a5,d0.w),d1
	jra Lnt_done
Lnt_take:
	addw d0,d0
	addw d0,d0
	movw 2(a2,d0),d0
	btst #2,1(a5)
	jeq Lnt_tsq1099
	andw #448,d4
	andw #28,d5
	addw d4,d5
Lnt_tsq1099:
	addw 2(a3,d5),d0
	movw d0,d5
	movw d5,a2
	addl #_net_in+24576,a2
	addqw #1,d6
	movl d6,d0
	andw #31,d0
	lslw #8,d0
	lea _net_ring+8,a3
	addl d0,a3
Lnt_capture:
	lea _net_product+32896,a5
	moveq #0,d7
	tstb 899(a4)
	jeq Lnt_white1115
	lea 128(a5),a5
	movl #-8323328,d7
Lnt_white1115:
	movw _net_out_bias,d1
	clrw -(a7)
	movl #0x80808080,d6
Lnt_takes_on:
	movl (a6)+,d0
	addl (a0)+,d0
	subl (a1)+,d0
	subl (a2)+,d0
	movl d0,(a3)+
	movl d0,d4
	andl d6,d4
	jeq Lnt_quiet1131
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x4086 | addw -122(a5,d4.w),d1
	.word 0xd275,0x0084 | addw -124(a5,d0.w),d1
	swap d0
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x4082 | addw -126(a5,d4.w),d1
	.word 0xd275,0x0080 | addw -128(a5,d0.w),d1
Lnt_quiet1131:
	movl (a6)+,d0
	addl (a0)+,d0
	subl (a1)+,d0
	subl (a2)+,d0
	movl d0,(a3)+
	movl d0,d4
	andl d6,d4
	jeq Lnt_quiet1151
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x408e | addw -114(a5,d4.w),d1
	.word 0xd275,0x008c | addw -116(a5,d0.w),d1
	swap d0
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x408a | addw -118(a5,d4.w),d1
	.word 0xd275,0x0088 | addw -120(a5,d0.w),d1
Lnt_quiet1151:
	movl (a6)+,d0
	addl (a0)+,d0
	subl (a1)+,d0
	subl (a2)+,d0
	movl d0,(a3)+
	movw d0,d4
	andw d6,d4
	jeq Lnt_quiet1171_3
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x4096 | addw -106(a5,d4.w),d1
	.word 0xd275,0x0094 | addw -108(a5,d0.w),d1
Lnt_quiet1171_3:
	swap d0
	movw d0,d4
	andw d6,d4
	jeq Lnt_quiet1171_1
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x4092 | addw -110(a5,d4.w),d1
	.word 0xd275,0x0090 | addw -112(a5,d0.w),d1
Lnt_quiet1171_1:
	movl (a6)+,d0
	addl (a0)+,d0
	subl (a1)+,d0
	subl (a2)+,d0
	movl d0,(a3)+
	movw d0,d4
	andw d6,d4
	jeq Lnt_quiet1195_3
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x409e | addw -98(a5,d4.w),d1
	.word 0xd275,0x009c | addw -100(a5,d0.w),d1
Lnt_quiet1195_3:
	swap d0
	movw d0,d4
	andw d6,d4
	jeq Lnt_quiet1195_1
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x409a | addw -102(a5,d4.w),d1
	.word 0xd275,0x0098 | addw -104(a5,d0.w),d1
Lnt_quiet1195_1:
	movl (a6)+,d0
	addl (a0)+,d0
	subl (a1)+,d0
	subl (a2)+,d0
	movl d0,(a3)+
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x40a6 | addw -90(a5,d4.w),d1
	.word 0xd275,0x00a4 | addw -92(a5,d0.w),d1
	swap d0
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x40a2 | addw -94(a5,d4.w),d1
	.word 0xd275,0x00a0 | addw -96(a5,d0.w),d1
	movl (a6)+,d0
	addl (a0)+,d0
	subl (a1)+,d0
	subl (a2)+,d0
	movl d0,(a3)+
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x40ae | addw -82(a5,d4.w),d1
	.word 0xd275,0x00ac | addw -84(a5,d0.w),d1
	swap d0
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x40aa | addw -86(a5,d4.w),d1
	.word 0xd275,0x00a8 | addw -88(a5,d0.w),d1
	movl (a6)+,d0
	addl (a0)+,d0
	subl (a1)+,d0
	subl (a2)+,d0
	movl d0,(a3)+
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x40b6 | addw -74(a5,d4.w),d1
	.word 0xd275,0x00b4 | addw -76(a5,d0.w),d1
	swap d0
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x40b2 | addw -78(a5,d4.w),d1
	.word 0xd275,0x00b0 | addw -80(a5,d0.w),d1
	movl (a6)+,d0
	addl (a0)+,d0
	subl (a1)+,d0
	subl (a2)+,d0
	movl d0,(a3)+
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x40be | addw -66(a5,d4.w),d1
	.word 0xd275,0x00bc | addw -68(a5,d0.w),d1
	swap d0
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x40ba | addw -70(a5,d4.w),d1
	.word 0xd275,0x00b8 | addw -72(a5,d0.w),d1
	movl (a6)+,d0
	addl (a0)+,d0
	subl (a1)+,d0
	subl (a2)+,d0
	movl d0,(a3)+
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x40c6 | addw -58(a5,d4.w),d1
	.word 0xd275,0x00c4 | addw -60(a5,d0.w),d1
	swap d0
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x40c2 | addw -62(a5,d4.w),d1
	.word 0xd275,0x00c0 | addw -64(a5,d0.w),d1
	movl (a6)+,d0
	addl (a0)+,d0
	subl (a1)+,d0
	subl (a2)+,d0
	movl d0,(a3)+
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x40ce | addw -50(a5,d4.w),d1
	.word 0xd275,0x00cc | addw -52(a5,d0.w),d1
	swap d0
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x40ca | addw -54(a5,d4.w),d1
	.word 0xd275,0x00c8 | addw -56(a5,d0.w),d1
	movl (a6)+,d0
	addl (a0)+,d0
	subl (a1)+,d0
	subl (a2)+,d0
	movl d0,(a3)+
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x40d6 | addw -42(a5,d4.w),d1
	.word 0xd275,0x00d4 | addw -44(a5,d0.w),d1
	swap d0
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x40d2 | addw -46(a5,d4.w),d1
	.word 0xd275,0x00d0 | addw -48(a5,d0.w),d1
	movl (a6)+,d0
	addl (a0)+,d0
	subl (a1)+,d0
	subl (a2)+,d0
	movl d0,(a3)+
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x40de | addw -34(a5,d4.w),d1
	.word 0xd275,0x00dc | addw -36(a5,d0.w),d1
	swap d0
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x40da | addw -38(a5,d4.w),d1
	.word 0xd275,0x00d8 | addw -40(a5,d0.w),d1
	movl (a6)+,d0
	addl (a0)+,d0
	subl (a1)+,d0
	subl (a2)+,d0
	movl d0,(a3)+
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x40e6 | addw -26(a5,d4.w),d1
	.word 0xd275,0x00e4 | addw -28(a5,d0.w),d1
	swap d0
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x40e2 | addw -30(a5,d4.w),d1
	.word 0xd275,0x00e0 | addw -32(a5,d0.w),d1
	movl (a6)+,d0
	addl (a0)+,d0
	subl (a1)+,d0
	subl (a2)+,d0
	movl d0,(a3)+
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x40ee | addw -18(a5,d4.w),d1
	.word 0xd275,0x00ec | addw -20(a5,d0.w),d1
	swap d0
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x40ea | addw -22(a5,d4.w),d1
	.word 0xd275,0x00e8 | addw -24(a5,d0.w),d1
	movl (a6)+,d0
	addl (a0)+,d0
	subl (a1)+,d0
	subl (a2)+,d0
	movl d0,(a3)+
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x40f6 | addw -10(a5,d4.w),d1
	.word 0xd275,0x00f4 | addw -12(a5,d0.w),d1
	swap d0
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x40f2 | addw -14(a5,d4.w),d1
	.word 0xd275,0x00f0 | addw -16(a5,d0.w),d1
	movl (a6)+,d0
	addl (a0)+,d0
	subl (a1)+,d0
	subl (a2)+,d0
	movl d0,(a3)+
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x40fe | addw -2(a5,d4.w),d1
	.word 0xd275,0x00fc | addw -4(a5,d0.w),d1
	swap d0
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x40fa | addw -6(a5,d4.w),d1
	.word 0xd275,0x00f8 | addw -8(a5,d0.w),d1
	addw d7,a5
	eorw #-512,d2
	movw d2,a0
	addl #_net_in+24576,a0
	eorw #-512,d3
	movw d3,a1
	addl #_net_in+24576,a1
	eorw #-512,d5
	movw d5,a2
	addl #_net_in+24576,a2
	movl (a6)+,d0
	addl (a0)+,d0
	subl (a1)+,d0
	subl (a2)+,d0
	movl d0,(a3)+
	movl d0,d4
	andl d6,d4
	jeq Lnt_quiet1421
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x4006 | addw 6(a5,d4.w),d1
	.word 0xd275,0x0004 | addw 4(a5,d0.w),d1
	swap d0
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x4002 | addw 2(a5,d4.w),d1
	.word 0xd275,0x0000 | addw 0(a5,d0.w),d1
Lnt_quiet1421:
	movl (a6)+,d0
	addl (a0)+,d0
	subl (a1)+,d0
	subl (a2)+,d0
	movl d0,(a3)+
	movl d0,d4
	andl d6,d4
	jeq Lnt_quiet1441
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x400e | addw 14(a5,d4.w),d1
	.word 0xd275,0x000c | addw 12(a5,d0.w),d1
	swap d0
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x400a | addw 10(a5,d4.w),d1
	.word 0xd275,0x0008 | addw 8(a5,d0.w),d1
Lnt_quiet1441:
	movl (a6)+,d0
	addl (a0)+,d0
	subl (a1)+,d0
	subl (a2)+,d0
	movl d0,(a3)+
	movw d0,d4
	andw d6,d4
	jeq Lnt_quiet1461_3
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x4016 | addw 22(a5,d4.w),d1
	.word 0xd275,0x0014 | addw 20(a5,d0.w),d1
Lnt_quiet1461_3:
	swap d0
	movw d0,d4
	andw d6,d4
	jeq Lnt_quiet1461_1
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x4012 | addw 18(a5,d4.w),d1
	.word 0xd275,0x0010 | addw 16(a5,d0.w),d1
Lnt_quiet1461_1:
	movl (a6)+,d0
	addl (a0)+,d0
	subl (a1)+,d0
	subl (a2)+,d0
	movl d0,(a3)+
	movw d0,d4
	andw d6,d4
	jeq Lnt_quiet1485_3
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x401e | addw 30(a5,d4.w),d1
	.word 0xd275,0x001c | addw 28(a5,d0.w),d1
Lnt_quiet1485_3:
	swap d0
	movw d0,d4
	andw d6,d4
	jeq Lnt_quiet1485_1
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x401a | addw 26(a5,d4.w),d1
	.word 0xd275,0x0018 | addw 24(a5,d0.w),d1
Lnt_quiet1485_1:
	movl (a6)+,d0
	addl (a0)+,d0
	subl (a1)+,d0
	subl (a2)+,d0
	movl d0,(a3)+
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x4026 | addw 38(a5,d4.w),d1
	.word 0xd275,0x0024 | addw 36(a5,d0.w),d1
	swap d0
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x4022 | addw 34(a5,d4.w),d1
	.word 0xd275,0x0020 | addw 32(a5,d0.w),d1
	movl (a6)+,d0
	addl (a0)+,d0
	subl (a1)+,d0
	subl (a2)+,d0
	movl d0,(a3)+
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x402e | addw 46(a5,d4.w),d1
	.word 0xd275,0x002c | addw 44(a5,d0.w),d1
	swap d0
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x402a | addw 42(a5,d4.w),d1
	.word 0xd275,0x0028 | addw 40(a5,d0.w),d1
	movl (a6)+,d0
	addl (a0)+,d0
	subl (a1)+,d0
	subl (a2)+,d0
	movl d0,(a3)+
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x4036 | addw 54(a5,d4.w),d1
	.word 0xd275,0x0034 | addw 52(a5,d0.w),d1
	swap d0
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x4032 | addw 50(a5,d4.w),d1
	.word 0xd275,0x0030 | addw 48(a5,d0.w),d1
	movl (a6)+,d0
	addl (a0)+,d0
	subl (a1)+,d0
	subl (a2)+,d0
	movl d0,(a3)+
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x403e | addw 62(a5,d4.w),d1
	.word 0xd275,0x003c | addw 60(a5,d0.w),d1
	swap d0
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x403a | addw 58(a5,d4.w),d1
	.word 0xd275,0x0038 | addw 56(a5,d0.w),d1
	movl (a6)+,d0
	addl (a0)+,d0
	subl (a1)+,d0
	subl (a2)+,d0
	movl d0,(a3)+
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x4046 | addw 70(a5,d4.w),d1
	.word 0xd275,0x0044 | addw 68(a5,d0.w),d1
	swap d0
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x4042 | addw 66(a5,d4.w),d1
	.word 0xd275,0x0040 | addw 64(a5,d0.w),d1
	movw d1,d0
	addw d0,d0
	jvc Lnt_look1586
	jbsr Lnt_wide
Lnt_look1586:
	movl (a6)+,d0
	addl (a0)+,d0
	subl (a1)+,d0
	subl (a2)+,d0
	movl d0,(a3)+
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x404e | addw 78(a5,d4.w),d1
	.word 0xd275,0x004c | addw 76(a5,d0.w),d1
	swap d0
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x404a | addw 74(a5,d4.w),d1
	.word 0xd275,0x0048 | addw 72(a5,d0.w),d1
	movl (a6)+,d0
	addl (a0)+,d0
	subl (a1)+,d0
	subl (a2)+,d0
	movl d0,(a3)+
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x4056 | addw 86(a5,d4.w),d1
	.word 0xd275,0x0054 | addw 84(a5,d0.w),d1
	swap d0
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x4052 | addw 82(a5,d4.w),d1
	.word 0xd275,0x0050 | addw 80(a5,d0.w),d1
	movl (a6)+,d0
	addl (a0)+,d0
	subl (a1)+,d0
	subl (a2)+,d0
	movl d0,(a3)+
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x405e | addw 94(a5,d4.w),d1
	.word 0xd275,0x005c | addw 92(a5,d0.w),d1
	swap d0
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x405a | addw 90(a5,d4.w),d1
	.word 0xd275,0x0058 | addw 88(a5,d0.w),d1
	movl (a6)+,d0
	addl (a0)+,d0
	subl (a1)+,d0
	subl (a2)+,d0
	movl d0,(a3)+
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x4066 | addw 102(a5,d4.w),d1
	.word 0xd275,0x0064 | addw 100(a5,d0.w),d1
	swap d0
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x4062 | addw 98(a5,d4.w),d1
	.word 0xd275,0x0060 | addw 96(a5,d0.w),d1
	movl (a6)+,d0
	addl (a0)+,d0
	subl (a1)+,d0
	subl (a2)+,d0
	movl d0,(a3)+
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x406e | addw 110(a5,d4.w),d1
	.word 0xd275,0x006c | addw 108(a5,d0.w),d1
	swap d0
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x406a | addw 106(a5,d4.w),d1
	.word 0xd275,0x0068 | addw 104(a5,d0.w),d1
	movl (a6)+,d0
	addl (a0)+,d0
	subl (a1)+,d0
	subl (a2)+,d0
	movl d0,(a3)+
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x4076 | addw 118(a5,d4.w),d1
	.word 0xd275,0x0074 | addw 116(a5,d0.w),d1
	swap d0
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x4072 | addw 114(a5,d4.w),d1
	.word 0xd275,0x0070 | addw 112(a5,d0.w),d1
	movl (a6)+,d0
	addl (a0)+,d0
	subl (a1)+,d0
	subl (a2)+,d0
	movl d0,(a3)+
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x407e | addw 126(a5,d4.w),d1
	.word 0xd275,0x007c | addw 124(a5,d0.w),d1
	swap d0
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x407a | addw 122(a5,d4.w),d1
	.word 0xd275,0x0078 | addw 120(a5,d0.w),d1
	lea _net_more+32928,a5
	swap d7
	addw d7,a5
	swap d7
	movw d2,a0
	addl #_net_more+32768,a0
	movw d3,a1
	addl #_net_more+32768,a1
	movw d5,a2
	addl #_net_more+32768,a2
	movl (a6)+,d0
	addl (a0)+,d0
	subl (a1)+,d0
	subl (a2)+,d0
	movl d0,(a3)+
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x4006 | addw 6(a5,d4.w),d1
	.word 0xd275,0x0004 | addw 4(a5,d0.w),d1
	swap d0
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x4002 | addw 2(a5,d4.w),d1
	.word 0xd275,0x0000 | addw 0(a5,d0.w),d1
	movl (a6)+,d0
	addl (a0)+,d0
	subl (a1)+,d0
	subl (a2)+,d0
	movl d0,(a3)+
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x400e | addw 14(a5,d4.w),d1
	.word 0xd275,0x000c | addw 12(a5,d0.w),d1
	swap d0
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x400a | addw 10(a5,d4.w),d1
	.word 0xd275,0x0008 | addw 8(a5,d0.w),d1
	movl (a6)+,d0
	addl (a0)+,d0
	subl (a1)+,d0
	subl (a2)+,d0
	movl d0,(a3)+
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x4016 | addw 22(a5,d4.w),d1
	.word 0xd275,0x0014 | addw 20(a5,d0.w),d1
	swap d0
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x4012 | addw 18(a5,d4.w),d1
	.word 0xd275,0x0010 | addw 16(a5,d0.w),d1
	movl (a6)+,d0
	addl (a0)+,d0
	subl (a1)+,d0
	subl (a2)+,d0
	movl d0,(a3)+
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x401e | addw 30(a5,d4.w),d1
	.word 0xd275,0x001c | addw 28(a5,d0.w),d1
	swap d0
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x401a | addw 26(a5,d4.w),d1
	.word 0xd275,0x0018 | addw 24(a5,d0.w),d1
	movl (a6)+,d0
	addl (a0)+,d0
	subl (a1)+,d0
	subl (a2)+,d0
	movl d0,(a3)+
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x4046 | addw 70(a5,d4.w),d1
	.word 0xd275,0x0044 | addw 68(a5,d0.w),d1
	swap d0
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x4042 | addw 66(a5,d4.w),d1
	.word 0xd275,0x0040 | addw 64(a5,d0.w),d1
	movl (a6)+,d0
	addl (a0)+,d0
	subl (a1)+,d0
	subl (a2)+,d0
	movl d0,(a3)+
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x404e | addw 78(a5,d4.w),d1
	.word 0xd275,0x004c | addw 76(a5,d0.w),d1
	swap d0
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x404a | addw 74(a5,d4.w),d1
	.word 0xd275,0x0048 | addw 72(a5,d0.w),d1
	movl (a6)+,d0
	addl (a0)+,d0
	subl (a1)+,d0
	subl (a2)+,d0
	movl d0,(a3)+
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x4056 | addw 86(a5,d4.w),d1
	.word 0xd275,0x0054 | addw 84(a5,d0.w),d1
	swap d0
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x4052 | addw 82(a5,d4.w),d1
	.word 0xd275,0x0050 | addw 80(a5,d0.w),d1
	movl (a6)+,d0
	addl (a0)+,d0
	subl (a1)+,d0
	subl (a2)+,d0
	movl d0,(a3)+
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x405e | addw 94(a5,d4.w),d1
	.word 0xd275,0x005c | addw 92(a5,d0.w),d1
	swap d0
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x405a | addw 90(a5,d4.w),d1
	.word 0xd275,0x0058 | addw 88(a5,d0.w),d1
	subw d7,a5
	eorw #-512,d2
	movw d2,a0
	addl #_net_more+32768,a0
	eorw #-512,d3
	movw d3,a1
	addl #_net_more+32768,a1
	eorw #-512,d5
	movw d5,a2
	addl #_net_more+32768,a2
	movl (a6)+,d0
	addl (a0)+,d0
	subl (a1)+,d0
	subl (a2)+,d0
	movl d0,(a3)+
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x4086 | addw -122(a5,d4.w),d1
	.word 0xd275,0x0084 | addw -124(a5,d0.w),d1
	swap d0
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x4082 | addw -126(a5,d4.w),d1
	.word 0xd275,0x0080 | addw -128(a5,d0.w),d1
	movl (a6)+,d0
	addl (a0)+,d0
	subl (a1)+,d0
	subl (a2)+,d0
	movl d0,(a3)+
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x408e | addw -114(a5,d4.w),d1
	.word 0xd275,0x008c | addw -116(a5,d0.w),d1
	swap d0
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x408a | addw -118(a5,d4.w),d1
	.word 0xd275,0x0088 | addw -120(a5,d0.w),d1
	movl (a6)+,d0
	addl (a0)+,d0
	subl (a1)+,d0
	subl (a2)+,d0
	movl d0,(a3)+
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x4096 | addw -106(a5,d4.w),d1
	.word 0xd275,0x0094 | addw -108(a5,d0.w),d1
	swap d0
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x4092 | addw -110(a5,d4.w),d1
	.word 0xd275,0x0090 | addw -112(a5,d0.w),d1
	movl (a6)+,d0
	addl (a0)+,d0
	subl (a1)+,d0
	subl (a2)+,d0
	movl d0,(a3)+
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x409e | addw -98(a5,d4.w),d1
	.word 0xd275,0x009c | addw -100(a5,d0.w),d1
	swap d0
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x409a | addw -102(a5,d4.w),d1
	.word 0xd275,0x0098 | addw -104(a5,d0.w),d1
	movl (a6)+,d0
	addl (a0)+,d0
	subl (a1)+,d0
	subl (a2)+,d0
	movl d0,(a3)+
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x40c6 | addw -58(a5,d4.w),d1
	.word 0xd275,0x00c4 | addw -60(a5,d0.w),d1
	swap d0
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x40c2 | addw -62(a5,d4.w),d1
	.word 0xd275,0x00c0 | addw -64(a5,d0.w),d1
	movl (a6)+,d0
	addl (a0)+,d0
	subl (a1)+,d0
	subl (a2)+,d0
	movl d0,(a3)+
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x40ce | addw -50(a5,d4.w),d1
	.word 0xd275,0x00cc | addw -52(a5,d0.w),d1
	swap d0
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x40ca | addw -54(a5,d4.w),d1
	.word 0xd275,0x00c8 | addw -56(a5,d0.w),d1
	movl (a6)+,d0
	addl (a0)+,d0
	subl (a1)+,d0
	subl (a2)+,d0
	movl d0,(a3)+
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x40d6 | addw -42(a5,d4.w),d1
	.word 0xd275,0x00d4 | addw -44(a5,d0.w),d1
	swap d0
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x40d2 | addw -46(a5,d4.w),d1
	.word 0xd275,0x00d0 | addw -48(a5,d0.w),d1
	movl (a6)+,d0
	addl (a0)+,d0
	subl (a1)+,d0
	subl (a2)+,d0
	movl d0,(a3)+
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x40de | addw -34(a5,d4.w),d1
	.word 0xd275,0x00dc | addw -36(a5,d0.w),d1
	swap d0
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x40da | addw -38(a5,d4.w),d1
	.word 0xd275,0x00d8 | addw -40(a5,d0.w),d1
	jra Lnt_done
| a step on the way (one of twelve in the middle game), or castling: the sums alone
Lnt_walk:
	movl 4(a5),d0
	jne Lnt_wtake
	addqw #1,d6
	movl d6,d0
	andw #31,d0
	lslw #8,d0
	lea _net_ring+8,a3
	addl d0,a3
	movw d3,-(a7)
	movw d2,-(a7)
	moveq #3,d4
Lnt_w0:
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
	dbra d4,Lnt_w0
	movw (a7),d2
	movw 2(a7),d3
	eorw #-512,d2
	movw d2,a0
	addl #_net_in+24576,a0
	eorw #-512,d3
	movw d3,a1
	addl #_net_in+24576,a1
	moveq #3,d4
Lnt_b0:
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
	dbra d4,Lnt_b0
	movw (a7),d2
	movw 2(a7),d3
	eorw #-512,d2
	movw d2,a0
	addl #_net_more+32768,a0
	eorw #-512,d3
	movw d3,a1
	addl #_net_more+32768,a1
	moveq #1,d4
Lnt_x0:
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
	dbra d4,Lnt_x0
	movw (a7)+,d2
	movw (a7)+,d3
	movw d2,a0
	addl #_net_more+32768,a0
	movw d3,a1
	addl #_net_more+32768,a1
	moveq #1,d4
Lnt_y0:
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
	dbra d4,Lnt_y0
	btst #3,1(a5)
	jne Lnt_castle
	jra Lnt_next
Lnt_wtake:
	addw d0,d0
	addw d0,d0
	movw 2(a2,d0),d0
	btst #2,1(a5)
	jeq Lnt_tsq2076
	andw #448,d4
	andw #28,d5
	addw d4,d5
Lnt_tsq2076:
	addw 2(a3,d5),d0
	movw d0,d5
	movw d5,a2
	addl #_net_in+24576,a2
	addqw #1,d6
	movl d6,d0
	andw #31,d0
	lslw #8,d0
	lea _net_ring+8,a3
	addl d0,a3
	movw d3,-(a7)
	movw d2,-(a7)
	moveq #3,d4
Lnt_w1:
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
	dbra d4,Lnt_w1
	movw (a7),d2
	movw 2(a7),d3
	eorw #-512,d2
	movw d2,a0
	addl #_net_in+24576,a0
	eorw #-512,d3
	movw d3,a1
	addl #_net_in+24576,a1
	eorw #-512,d5
	movw d5,a2
	addl #_net_in+24576,a2
	moveq #3,d4
Lnt_b1:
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
	dbra d4,Lnt_b1
	movw (a7),d2
	movw 2(a7),d3
	eorw #-512,d2
	movw d2,a0
	addl #_net_more+32768,a0
	eorw #-512,d3
	movw d3,a1
	addl #_net_more+32768,a1
	movw d5,a2
	addl #_net_more+32768,a2
	moveq #1,d4
Lnt_x1:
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
	dbra d4,Lnt_x1
	movw (a7)+,d2
	movw (a7)+,d3
	movw d2,a0
	addl #_net_more+32768,a0
	movw d3,a1
	addl #_net_more+32768,a1
	eorw #-512,d5
	movw d5,a2
	addl #_net_more+32768,a2
	moveq #1,d4
Lnt_y1:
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
	dbra d4,Lnt_y1
Lnt_next:
	subqw #1,d7
	jeq Lnt_last
| the place on the way holds now as well: the next record keeps its key; its sums are the next step's start
	lea 60(a5),a5
	lea -200(a3),a6
	movl d7,d0
	addw d0,d0
	addw d0,d0
	cmpw 1590(a4),d0
	jcc Lnt_ahead
Lnt_name:
	movl 24(a5),(a6)+
	movl 28(a5),(a6)+
	jra Lnt_step
| few pieces: does one of the d7 moves from here on (a5 the first) promote? Then this may be an ending of kings and pawns,
| and its place gets no name
Lnt_ahead:
	movl a5,a0
	movw d7,d1
	subqw #1,d1
Lnt_look:
	movl (a0),d0
	andl #114688,d0
	jne Lnt_nameless
	lea 60(a0),a0
	dbra d1,Lnt_look
	jra Lnt_name
Lnt_nameless:
	clrl (a6)+
	clrl (a6)+
	jra Lnt_step
Lnt_last:
	lea -192(a3),a0
| the output alone, from the sums at a0: after castling, a null move or a count, or where the ply's place holds
Lnt_out:
	lea _net_product+32896,a5
	moveq #0,d7
	tstb 899(a4)
	jeq Lnt_white2231
	lea 128(a5),a5
	movl #-8323328,d7
Lnt_white2231:
	movw _net_out_bias,d1
	clrw -(a7)
	moveq #1,d3
Lnt_view:
	moveq #15,d2
Lnt_four:
	movl (a0)+,d0
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x4086 | addw -122(a5,d4.w),d1
	.word 0xd275,0x0084 | addw -124(a5,d0.w),d1
	swap d0
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x4082 | addw -126(a5,d4.w),d1
	.word 0xd275,0x0080 | addw -128(a5,d0.w),d1
	addqw #8,a5
	dbra d2,Lnt_four
	addw d7,a5
	movw d1,d0
	addw d0,d0
	jvc Lnt_look2261
	jbsr Lnt_wide
Lnt_look2261:
	dbra d3,Lnt_view
	lea _net_more+33056,a5
	swap d7
	addw d7,a5
	swap d7
	moveq #1,d3
Lnt_mview:
	moveq #1,d2
Lnt_mgroup:
	moveq #3,d5
Lnt_mfour:
	movl (a0)+,d0
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x4086 | addw -122(a5,d4.w),d1
	.word 0xd275,0x0084 | addw -124(a5,d0.w),d1
	swap d0
	moveb d0,(a7)
	movw (a7),d4
	clrb d0
	.word 0xd275,0x4082 | addw -126(a5,d4.w),d1
	.word 0xd275,0x0080 | addw -128(a5,d0.w),d1
	addqw #8,a5
	dbra d5,Lnt_mfour
	lea 32(a5),a5
	dbra d2,Lnt_mgroup
	lea -256(a5),a5
	subw d7,a5
	dbra d3,Lnt_mview
Lnt_done:
	movw d1,d0
	addw d1,d1
	jvs Lnt_large
	asrw #2,d0
	extl d0
	addqw #2,a7
	moveml (a7)+,#<a0,d4,d5,d6,d7,a3,a5,a6>
	movw d0,4(a0)
	rts
| a large total may have left the word: c/net.c adds it once more in 32 bits. The key in the memo says whose value this is.
Lnt_large:
	addqw #2,a7
	moveml (a7)+,#<a0,d4,d5,d6,d7,a3,a5,a6>
Lnt_again:
	movl a0,-(a7)
	movl (a0),-(a7)
	movl a4,-(a7)
	jbsr _net_large
	addql #8,a7
	movl (a7)+,a0
	movw d0,4(a0)
	rts
| Seen on the way: the pass goes on, for the sums' sake, and returns to Lnt_seen. 38(a7): behind the caller's place here, the
| scratch word and the eight registers.
Lnt_wide:
	cmpl #Lnt_seen,38(a7)
	jeq Lnt_wide_on
	movl 38(a7),_net_back
	movl #Lnt_seen,38(a7)
Lnt_wide_on:
	rts
Lnt_seen:
	movl _net_back,-(a7)
	jra Lnt_again
| a null move: the sums stay
Lnt_pass:
	addqw #1,d6
	movl d6,d0
	andw #31,d0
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
| the hand-set evaluation, its material and piece-square sums counted first: make_move() may not have kept them
| (WILLI_LATE_SUMS). d0 the square, then 16 * the square; d1 the piece << 11, then its record; d2 mg, d3 eg
Lnt_left:
	movl a0,-(a7)
	jbsr Lnt_kind
	movl (a7)+,a0
	movw d0,4(a0)
	rts
	.globl _net_hand_68k_r
_net_hand_68k_r:                        | from evaluate.s: a search without the network (net_prepare())
Lnt_kind:
	tstw 1590(a4)
	jeq Lnt_pawns
Lnt_hand:
	movl d4,-(a7)
	moveq #0,d2
	moveq #0,d3
	lea 194(a4),a1
	lea _piece_sq+8,a2
	lea 912(a4),a0
	movw 1042(a4),d4
	subqw #1,d4
Lnt_man0:
	movl (a0)+,d0
	addw d0,d0
	addw d0,d0
	movw 0(a1,d0),d1
	rorw #5,d1
	addw d0,d0
	addw d0,d0
	addw d0,d1
	addl 0(a2,d1.w),d2
	addl 4(a2,d1.w),d3
	dbra d4,Lnt_man0
	lea 976(a4),a0
	movw 1046(a4),d4
	subqw #1,d4
Lnt_man1:
	movl (a0)+,d0
	addw d0,d0
	addw d0,d0
	movw 0(a1,d0),d1
	rorw #5,d1
	addw d0,d0
	addw d0,d0
	addw d0,d1
	addl 0(a2,d1.w),d2
	addl 4(a2,d1.w),d3
	dbra d4,Lnt_man1
	movl d2,1580(a4)
	movl d3,1584(a4)
	movl (a7)+,d4
	jra _evaluate_hand_68k_r
Lnt_pawns:
	moveq #1,d0
	cmpb 1043(a4),d0
	jeq Lnt_pawns_bare
	cmpb 1047(a4),d0
	jne Lnt_hand
Lnt_pawns_bare:
	tstl _eval_bare_pawns
	jeq Lnt_hand
	jbsr Lnt_hand
	tstl d0
	jpl Lnt_half
	addql #1,d0
Lnt_half:
	asrl #1,d0
	rts
