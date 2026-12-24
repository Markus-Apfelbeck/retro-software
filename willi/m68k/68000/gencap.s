| Written for the 68000 by m68k/gen/native000.py (gen_asm68k.py); do not edit.
| gen_captures_68k(b, moves): movegen.c gen_captures(), the same moves in the same order.
| Register entries: _gen_captures_68k_r (a4 the board, a3 its squares, a0 where the moves go; their count
| back in d0) and _gen_captures_keys_68k_r, which also writes the order key of the quiescence for each as
| a word to a1 (16 x the rank of the victim, queen 1 to pawn 5, + the kind of the capturing piece;
| promotions 8, less the victim if they capture) and takes in d0 the victims wanted, one bit a
| kind (bit 1 pawn .. bit 6 king): a victim left out is not generated, promotions and en passant are.
| a0 low words of the squares, a1 moves out, a2 piece list, a3 cell of from, a5 keys out, a6 the pawn
| code of the side, with or without an en passant square; d0 the cell read, d1 from, d2 the code of an
| own pawn, d3 the move (its high word is F_CAPTURE), d4 from x 129, d5 the key constant of the side, d6 the
| victims as a bit mask of piece codes, d7 pieces left - 1.
	.text
	.align 1
	.globl _gen_captures_68k
	.globl _gen_captures_68k_r
	.globl _gen_captures_keys_68k_r
_gen_captures_68k:
	moveml #<a2,a3,a4,d2,d3>,-(a7)
	movl 24(a7),a4
	movl 28(a7),a0
	lea 192(a4),a3
	jbsr _gen_captures_68k_r
	moveml (a7)+,#<a2,a3,a4,d2,d3>
	rts
_gen_captures_68k_r:
	lea -512(a7),a7
	movl a7,a1
	moveq #0x7e,d0
	jbsr _gen_captures_keys_68k_r
	lea 512(a7),a7
	rts
_gen_captures_keys_68k_r:
	moveml #<a3,a5,a6,d4,d5,d6,d7>,-(a7)
	movl a0,-(a7)
	movl a1,a5
	movl a0,a1
	lea 2(a3),a0
	moveq #0,d6
	movb d0,d6
	movl #131072,d3
	movw 1566(a4),d0
	tstb 899(a4)
	jne Lgc_b_start
Lgc_w_start:
	lslw #8,d6
	movw 1042(a4),d7
	lea 912(a4),a2
	moveq #1,d2
	movw #224,d5
	lea Lgc_w_pawn,a6
	cmpw #127,d0
	jeq Lgc_w_go
	lea Lgc_w_epawn,a6
Lgc_w_go:
	jra Lgc_next
Lgc_b_start:
	movw 1046(a4),d7
	lea 976(a4),a2
	moveq #9,d2
	movw #96,d5
	lea Lgc_b_pawn,a6
	cmpw #127,d0
	jeq Lgc_b_go
	lea Lgc_b_epawn,a6
Lgc_b_go:
Lgc_next:
	dbra d7,Lgc_piece
Lgc_done:
	movl a1,d0
	subl (a7)+,d0
	lsrw #2,d0
	moveml (a7)+,#<a3,a5,a6,d4,d5,d6,d7>
	rts
Lgc_w_epawn:
	cmpw #96,d1
	jcc Lgc_w_promo
	movw 60(a3),d0
	btst d0,d6
	jne Lgc_w_epawn_l
Lgc_w_epawn_lx:
	movw 68(a3),d0
	btst d0,d6
	jne Lgc_w_epawn_r
Lgc_w_epawn_rx:
	movl d1,d0
	addw #15,d0
	cmpw 1566(a4),d0
	jeq Lgc_w_epawn_e
	addqw #2,d0
	cmpw 1566(a4),d0
	jeq Lgc_w_epawn_e
	dbra d7,Lgc_piece
	jra Lgc_done
Lgc_w_epawn_l:
	movw d1,d3
	lslw #7,d3
	addw d1,d3
	addw #1920,d3
	movl d3,(a1)+
	lslb #4,d0
	negw d0
	addw d5,d0
	addqw #1,d0
	movw d0,(a5)+
	jra Lgc_w_epawn_lx
Lgc_w_epawn_r:
	movw d1,d3
	lslw #7,d3
	addw d1,d3
	addw #2176,d3
	movl d3,(a1)+
	lslb #4,d0
	negw d0
	addw d5,d0
	addqw #1,d0
	movw d0,(a5)+
	jra Lgc_w_epawn_rx
Lgc_w_epawn_e:
	lslw #7,d0
	orw d1,d0
	orl #393216,d0
	movl d0,(a1)+
	movw #81,(a5)+
	jra Lgc_next
Lgc_w_pawn:
	cmpw #96,d1
	jcc Lgc_w_promo
	movw 60(a3),d0
	btst d0,d6
	jne Lgc_w_pawn_l
Lgc_w_pawn_lx:
	movw 68(a3),d0
	btst d0,d6
	jne Lgc_w_pawn_r
Lgc_w_pawn_rx:
	dbra d7,Lgc_piece
	jra Lgc_done
Lgc_w_pawn_l:
	movw d1,d3
	lslw #7,d3
	addw d1,d3
	addw #1920,d3
	movl d3,(a1)+
	lslb #4,d0
	negw d0
	addw d5,d0
	addqw #1,d0
	movw d0,(a5)+
	jra Lgc_w_pawn_lx
Lgc_w_pawn_r:
	movw d1,d3
	lslw #7,d3
	addw d1,d3
	addw #2176,d3
	movl d3,(a1)+
	lslb #4,d0
	negw d0
	addw d5,d0
	addqw #1,d0
	movw d0,(a5)+
	jra Lgc_w_pawn_rx
Lgc_w_promo:
	movl d1,d3
	lsll #7,d3
	addl d1,d3
	tstw 64(a3)
	jne Lgc_w_pcap
	movl d3,d0
	addl #83968,d0
	movl d0,(a1)+
	movw #8,(a5)+
Lgc_w_pcap:
	movw #32256,d4
	movw 60(a3),d0
	cmpw #15,d0
	jhi Lgc_w_pp_l
	btst d0,d4
	jeq Lgc_w_pp_l
	andw #7,d0
	negw d0
	addqw #8,d0
	movw d0,(a5)+
	movl d3,d0
	addl #214912,d0
	movl d0,(a1)+
Lgc_w_pp_l:
	movw 68(a3),d0
	cmpw #15,d0
	jhi Lgc_w_pp_r
	btst d0,d4
	jeq Lgc_w_pp_r
	andw #7,d0
	negw d0
	addqw #8,d0
	movw d0,(a5)+
	movl d3,d0
	addl #215168,d0
	movl d0,(a1)+
Lgc_w_pp_r:
	movl #131072,d3
	jra Lgc_next
Lgc_b_epawn:
	cmpw #32,d1
	jcs Lgc_b_promo
	movw -68(a3),d0
	btst d0,d6
	jne Lgc_b_epawn_l
Lgc_b_epawn_lx:
	movw -60(a3),d0
	btst d0,d6
	jne Lgc_b_epawn_r
Lgc_b_epawn_rx:
	movl d1,d0
	addw #-17,d0
	cmpw 1566(a4),d0
	jeq Lgc_b_epawn_e
	addqw #2,d0
	cmpw 1566(a4),d0
	jeq Lgc_b_epawn_e
	dbra d7,Lgc_piece
	jra Lgc_done
Lgc_b_epawn_l:
	movw d1,d3
	lslw #7,d3
	addw d1,d3
	addw #-2176,d3
	movl d3,(a1)+
	lslb #4,d0
	negw d0
	addw d5,d0
	addqw #1,d0
	movw d0,(a5)+
	jra Lgc_b_epawn_lx
Lgc_b_epawn_r:
	movw d1,d3
	lslw #7,d3
	addw d1,d3
	addw #-1920,d3
	movl d3,(a1)+
	lslb #4,d0
	negw d0
	addw d5,d0
	addqw #1,d0
	movw d0,(a5)+
	jra Lgc_b_epawn_rx
Lgc_b_epawn_e:
	lslw #7,d0
	orw d1,d0
	orl #393216,d0
	movl d0,(a1)+
	movw #81,(a5)+
	jra Lgc_next
Lgc_b_pawn:
	cmpw #32,d1
	jcs Lgc_b_promo
	movw -68(a3),d0
	btst d0,d6
	jne Lgc_b_pawn_l
Lgc_b_pawn_lx:
	movw -60(a3),d0
	btst d0,d6
	jne Lgc_b_pawn_r
Lgc_b_pawn_rx:
	dbra d7,Lgc_piece
	jra Lgc_done
Lgc_b_pawn_l:
	movw d1,d3
	lslw #7,d3
	addw d1,d3
	addw #-2176,d3
	movl d3,(a1)+
	lslb #4,d0
	negw d0
	addw d5,d0
	addqw #1,d0
	movw d0,(a5)+
	jra Lgc_b_pawn_lx
Lgc_b_pawn_r:
	movw d1,d3
	lslw #7,d3
	addw d1,d3
	addw #-1920,d3
	movl d3,(a1)+
	lslb #4,d0
	negw d0
	addw d5,d0
	addqw #1,d0
	movw d0,(a5)+
	jra Lgc_b_pawn_rx
Lgc_b_promo:
	movl d1,d3
	lsll #7,d3
	addl d1,d3
	tstw -64(a3)
	jne Lgc_b_pcap
	movl d3,d0
	addl #79872,d0
	movl d0,(a1)+
	movw #8,(a5)+
Lgc_b_pcap:
	movw #126,d4
	movw -68(a3),d0
	cmpw #15,d0
	jhi Lgc_b_pp_l
	btst d0,d4
	jeq Lgc_b_pp_l
	andw #7,d0
	negw d0
	addqw #8,d0
	movw d0,(a5)+
	movl d3,d0
	addl #210816,d0
	movl d0,(a1)+
Lgc_b_pp_l:
	movw -60(a3),d0
	cmpw #15,d0
	jhi Lgc_b_pp_r
	btst d0,d4
	jeq Lgc_b_pp_r
	andw #7,d0
	negw d0
	addqw #8,d0
	movw d0,(a5)+
	movl d3,d0
	addl #211072,d0
	movl d0,(a1)+
Lgc_b_pp_r:
	movl #131072,d3
	jra Lgc_next
Lgc_piece:
	movl (a2)+,d1
	movl d1,d0
	addw d0,d0
	addw d0,d0
	lea 0(a0,d0),a3
	movw (a3),d0
	subw d2,d0
	jne Lgc_np
	jmp (a6)
Lgc_np:
	subqw #1,d0
	jeq Lgc_knight
	subqw #1,d0
	jeq Lgc_bishop
	subqw #1,d0
	jeq Lgc_rook
	subqw #1,d0
	jeq Lgc_queen
Lgc_king:
	movw 4(a3),d0
	btst d0,d6
	jne Lgc_king_0c
Lgc_king_0:
	movw -4(a3),d0
	btst d0,d6
	jne Lgc_king_1c
Lgc_king_1:
	movw 64(a3),d0
	btst d0,d6
	jne Lgc_king_2c
Lgc_king_2:
	movw -64(a3),d0
	btst d0,d6
	jne Lgc_king_3c
Lgc_king_3:
	movw 60(a3),d0
	btst d0,d6
	jne Lgc_king_4c
Lgc_king_4:
	movw -60(a3),d0
	btst d0,d6
	jne Lgc_king_5c
Lgc_king_5:
	movw 68(a3),d0
	btst d0,d6
	jne Lgc_king_6c
Lgc_king_6:
	movw -68(a3),d0
	btst d0,d6
	jne Lgc_king_7c
Lgc_king_7:
	dbra d7,Lgc_piece
	jra Lgc_done
Lgc_king_0c:
	movw #128,d3
	movw d1,d4
	lslw #7,d4
	addw d1,d4
	addw d4,d3
	movl d3,(a1)+
	lslb #4,d0
	negw d0
	addw d5,d0
	addqw #6,d0
	movw d0,(a5)+
	jra Lgc_king_0
Lgc_king_1c:
	movw #-128,d3
	movw d1,d4
	lslw #7,d4
	addw d1,d4
	addw d4,d3
	movl d3,(a1)+
	lslb #4,d0
	negw d0
	addw d5,d0
	addqw #6,d0
	movw d0,(a5)+
	jra Lgc_king_1
Lgc_king_2c:
	movw #2048,d3
	movw d1,d4
	lslw #7,d4
	addw d1,d4
	addw d4,d3
	movl d3,(a1)+
	lslb #4,d0
	negw d0
	addw d5,d0
	addqw #6,d0
	movw d0,(a5)+
	jra Lgc_king_2
Lgc_king_3c:
	movw #-2048,d3
	movw d1,d4
	lslw #7,d4
	addw d1,d4
	addw d4,d3
	movl d3,(a1)+
	lslb #4,d0
	negw d0
	addw d5,d0
	addqw #6,d0
	movw d0,(a5)+
	jra Lgc_king_3
Lgc_king_4c:
	movw #1920,d3
	movw d1,d4
	lslw #7,d4
	addw d1,d4
	addw d4,d3
	movl d3,(a1)+
	lslb #4,d0
	negw d0
	addw d5,d0
	addqw #6,d0
	movw d0,(a5)+
	jra Lgc_king_4
Lgc_king_5c:
	movw #-1920,d3
	movw d1,d4
	lslw #7,d4
	addw d1,d4
	addw d4,d3
	movl d3,(a1)+
	lslb #4,d0
	negw d0
	addw d5,d0
	addqw #6,d0
	movw d0,(a5)+
	jra Lgc_king_5
Lgc_king_6c:
	movw #2176,d3
	movw d1,d4
	lslw #7,d4
	addw d1,d4
	addw d4,d3
	movl d3,(a1)+
	lslb #4,d0
	negw d0
	addw d5,d0
	addqw #6,d0
	movw d0,(a5)+
	jra Lgc_king_6
Lgc_king_7c:
	movw #-2176,d3
	movw d1,d4
	lslw #7,d4
	addw d1,d4
	addw d4,d3
	movl d3,(a1)+
	lslb #4,d0
	negw d0
	addw d5,d0
	addqw #6,d0
	movw d0,(a5)+
	jra Lgc_king_7
Lgc_knight:
	movw 132(a3),d0
	btst d0,d6
	jne Lgc_knight_0c
Lgc_knight_0:
	movw 124(a3),d0
	btst d0,d6
	jne Lgc_knight_1c
Lgc_knight_1:
	movw 72(a3),d0
	btst d0,d6
	jne Lgc_knight_2c
Lgc_knight_2:
	movw 56(a3),d0
	btst d0,d6
	jne Lgc_knight_3c
Lgc_knight_3:
	movw -56(a3),d0
	btst d0,d6
	jne Lgc_knight_4c
Lgc_knight_4:
	movw -72(a3),d0
	btst d0,d6
	jne Lgc_knight_5c
Lgc_knight_5:
	movw -124(a3),d0
	btst d0,d6
	jne Lgc_knight_6c
Lgc_knight_6:
	movw -132(a3),d0
	btst d0,d6
	jne Lgc_knight_7c
Lgc_knight_7:
	dbra d7,Lgc_piece
	jra Lgc_done
Lgc_knight_0c:
	movw #4224,d3
	movw d1,d4
	lslw #7,d4
	addw d1,d4
	addw d4,d3
	movl d3,(a1)+
	lslb #4,d0
	negw d0
	addw d5,d0
	addqw #2,d0
	movw d0,(a5)+
	jra Lgc_knight_0
Lgc_knight_1c:
	movw #3968,d3
	movw d1,d4
	lslw #7,d4
	addw d1,d4
	addw d4,d3
	movl d3,(a1)+
	lslb #4,d0
	negw d0
	addw d5,d0
	addqw #2,d0
	movw d0,(a5)+
	jra Lgc_knight_1
Lgc_knight_2c:
	movw #2304,d3
	movw d1,d4
	lslw #7,d4
	addw d1,d4
	addw d4,d3
	movl d3,(a1)+
	lslb #4,d0
	negw d0
	addw d5,d0
	addqw #2,d0
	movw d0,(a5)+
	jra Lgc_knight_2
Lgc_knight_3c:
	movw #1792,d3
	movw d1,d4
	lslw #7,d4
	addw d1,d4
	addw d4,d3
	movl d3,(a1)+
	lslb #4,d0
	negw d0
	addw d5,d0
	addqw #2,d0
	movw d0,(a5)+
	jra Lgc_knight_3
Lgc_knight_4c:
	movw #-1792,d3
	movw d1,d4
	lslw #7,d4
	addw d1,d4
	addw d4,d3
	movl d3,(a1)+
	lslb #4,d0
	negw d0
	addw d5,d0
	addqw #2,d0
	movw d0,(a5)+
	jra Lgc_knight_4
Lgc_knight_5c:
	movw #-2304,d3
	movw d1,d4
	lslw #7,d4
	addw d1,d4
	addw d4,d3
	movl d3,(a1)+
	lslb #4,d0
	negw d0
	addw d5,d0
	addqw #2,d0
	movw d0,(a5)+
	jra Lgc_knight_5
Lgc_knight_6c:
	movw #-3968,d3
	movw d1,d4
	lslw #7,d4
	addw d1,d4
	addw d4,d3
	movl d3,(a1)+
	lslb #4,d0
	negw d0
	addw d5,d0
	addqw #2,d0
	movw d0,(a5)+
	jra Lgc_knight_6
Lgc_knight_7c:
	movw #-4224,d3
	movw d1,d4
	lslw #7,d4
	addw d1,d4
	addw d4,d3
	movl d3,(a1)+
	lslb #4,d0
	negw d0
	addw d5,d0
	addqw #2,d0
	movw d0,(a5)+
	jra Lgc_knight_7
Lgc_bishop:
	movw 60(a3),d0
	jne Lgc_bishop_0_1
	movw 120(a3),d0
	jne Lgc_bishop_0_2
	movw 180(a3),d0
	jne Lgc_bishop_0_3
	movw 240(a3),d0
	jne Lgc_bishop_0_4
	movw 300(a3),d0
	jne Lgc_bishop_0_5
	movw 360(a3),d0
	jne Lgc_bishop_0_6
	movw 420(a3),d0
	jne Lgc_bishop_0_7
	jra Lgc_bishop_0
Lgc_bishop_0_7:
	btst d0,d6
	jeq Lgc_bishop_0
	movw #13440,d3
	jra Lgc_bishop_0_e
Lgc_bishop_0_6:
	btst d0,d6
	jeq Lgc_bishop_0
	movw #11520,d3
	jra Lgc_bishop_0_e
Lgc_bishop_0_5:
	btst d0,d6
	jeq Lgc_bishop_0
	movw #9600,d3
	jra Lgc_bishop_0_e
Lgc_bishop_0_4:
	btst d0,d6
	jeq Lgc_bishop_0
	movw #7680,d3
	jra Lgc_bishop_0_e
Lgc_bishop_0_3:
	btst d0,d6
	jeq Lgc_bishop_0
	movw #5760,d3
	jra Lgc_bishop_0_e
Lgc_bishop_0_2:
	btst d0,d6
	jeq Lgc_bishop_0
	movw #3840,d3
	jra Lgc_bishop_0_e
Lgc_bishop_0_1:
	btst d0,d6
	jeq Lgc_bishop_0
	movw #1920,d3
Lgc_bishop_0_e:
	movw d1,d4
	lslw #7,d4
	addw d1,d4
	addw d4,d3
	movl d3,(a1)+
	lslb #4,d0
	negw d0
	addw d5,d0
	addqw #3,d0
	movw d0,(a5)+
Lgc_bishop_0:
	movw 68(a3),d0
	jne Lgc_bishop_1_1
	movw 136(a3),d0
	jne Lgc_bishop_1_2
	movw 204(a3),d0
	jne Lgc_bishop_1_3
	movw 272(a3),d0
	jne Lgc_bishop_1_4
	movw 340(a3),d0
	jne Lgc_bishop_1_5
	movw 408(a3),d0
	jne Lgc_bishop_1_6
	movw 476(a3),d0
	jne Lgc_bishop_1_7
	jra Lgc_bishop_1
Lgc_bishop_1_7:
	btst d0,d6
	jeq Lgc_bishop_1
	movw #15232,d3
	jra Lgc_bishop_1_e
Lgc_bishop_1_6:
	btst d0,d6
	jeq Lgc_bishop_1
	movw #13056,d3
	jra Lgc_bishop_1_e
Lgc_bishop_1_5:
	btst d0,d6
	jeq Lgc_bishop_1
	movw #10880,d3
	jra Lgc_bishop_1_e
Lgc_bishop_1_4:
	btst d0,d6
	jeq Lgc_bishop_1
	movw #8704,d3
	jra Lgc_bishop_1_e
Lgc_bishop_1_3:
	btst d0,d6
	jeq Lgc_bishop_1
	movw #6528,d3
	jra Lgc_bishop_1_e
Lgc_bishop_1_2:
	btst d0,d6
	jeq Lgc_bishop_1
	movw #4352,d3
	jra Lgc_bishop_1_e
Lgc_bishop_1_1:
	btst d0,d6
	jeq Lgc_bishop_1
	movw #2176,d3
Lgc_bishop_1_e:
	movw d1,d4
	lslw #7,d4
	addw d1,d4
	addw d4,d3
	movl d3,(a1)+
	lslb #4,d0
	negw d0
	addw d5,d0
	addqw #3,d0
	movw d0,(a5)+
Lgc_bishop_1:
	movw -60(a3),d0
	jne Lgc_bishop_2_1
	movw -120(a3),d0
	jne Lgc_bishop_2_2
	movw -180(a3),d0
	jne Lgc_bishop_2_3
	movw -240(a3),d0
	jne Lgc_bishop_2_4
	movw -300(a3),d0
	jne Lgc_bishop_2_5
	movw -360(a3),d0
	jne Lgc_bishop_2_6
	movw -420(a3),d0
	jne Lgc_bishop_2_7
	jra Lgc_bishop_2
Lgc_bishop_2_7:
	btst d0,d6
	jeq Lgc_bishop_2
	movw #-13440,d3
	jra Lgc_bishop_2_e
Lgc_bishop_2_6:
	btst d0,d6
	jeq Lgc_bishop_2
	movw #-11520,d3
	jra Lgc_bishop_2_e
Lgc_bishop_2_5:
	btst d0,d6
	jeq Lgc_bishop_2
	movw #-9600,d3
	jra Lgc_bishop_2_e
Lgc_bishop_2_4:
	btst d0,d6
	jeq Lgc_bishop_2
	movw #-7680,d3
	jra Lgc_bishop_2_e
Lgc_bishop_2_3:
	btst d0,d6
	jeq Lgc_bishop_2
	movw #-5760,d3
	jra Lgc_bishop_2_e
Lgc_bishop_2_2:
	btst d0,d6
	jeq Lgc_bishop_2
	movw #-3840,d3
	jra Lgc_bishop_2_e
Lgc_bishop_2_1:
	btst d0,d6
	jeq Lgc_bishop_2
	movw #-1920,d3
Lgc_bishop_2_e:
	movw d1,d4
	lslw #7,d4
	addw d1,d4
	addw d4,d3
	movl d3,(a1)+
	lslb #4,d0
	negw d0
	addw d5,d0
	addqw #3,d0
	movw d0,(a5)+
Lgc_bishop_2:
	movw -68(a3),d0
	jne Lgc_bishop_3_1
	movw -136(a3),d0
	jne Lgc_bishop_3_2
	movw -204(a3),d0
	jne Lgc_bishop_3_3
	movw -272(a3),d0
	jne Lgc_bishop_3_4
	movw -340(a3),d0
	jne Lgc_bishop_3_5
	movw -408(a3),d0
	jne Lgc_bishop_3_6
	movw -476(a3),d0
	jne Lgc_bishop_3_7
	jra Lgc_bishop_3
Lgc_bishop_3_7:
	btst d0,d6
	jeq Lgc_bishop_3
	movw #-15232,d3
	jra Lgc_bishop_3_e
Lgc_bishop_3_6:
	btst d0,d6
	jeq Lgc_bishop_3
	movw #-13056,d3
	jra Lgc_bishop_3_e
Lgc_bishop_3_5:
	btst d0,d6
	jeq Lgc_bishop_3
	movw #-10880,d3
	jra Lgc_bishop_3_e
Lgc_bishop_3_4:
	btst d0,d6
	jeq Lgc_bishop_3
	movw #-8704,d3
	jra Lgc_bishop_3_e
Lgc_bishop_3_3:
	btst d0,d6
	jeq Lgc_bishop_3
	movw #-6528,d3
	jra Lgc_bishop_3_e
Lgc_bishop_3_2:
	btst d0,d6
	jeq Lgc_bishop_3
	movw #-4352,d3
	jra Lgc_bishop_3_e
Lgc_bishop_3_1:
	btst d0,d6
	jeq Lgc_bishop_3
	movw #-2176,d3
Lgc_bishop_3_e:
	movw d1,d4
	lslw #7,d4
	addw d1,d4
	addw d4,d3
	movl d3,(a1)+
	lslb #4,d0
	negw d0
	addw d5,d0
	addqw #3,d0
	movw d0,(a5)+
Lgc_bishop_3:
	dbra d7,Lgc_piece
	jra Lgc_done
Lgc_rook:
	movw 4(a3),d0
	jne Lgc_rook_0_1
	movw 8(a3),d0
	jne Lgc_rook_0_2
	movw 12(a3),d0
	jne Lgc_rook_0_3
	movw 16(a3),d0
	jne Lgc_rook_0_4
	movw 20(a3),d0
	jne Lgc_rook_0_5
	movw 24(a3),d0
	jne Lgc_rook_0_6
	movw 28(a3),d0
	jne Lgc_rook_0_7
	jra Lgc_rook_0
Lgc_rook_0_7:
	btst d0,d6
	jeq Lgc_rook_0
	movw #896,d3
	jra Lgc_rook_0_e
Lgc_rook_0_6:
	btst d0,d6
	jeq Lgc_rook_0
	movw #768,d3
	jra Lgc_rook_0_e
Lgc_rook_0_5:
	btst d0,d6
	jeq Lgc_rook_0
	movw #640,d3
	jra Lgc_rook_0_e
Lgc_rook_0_4:
	btst d0,d6
	jeq Lgc_rook_0
	movw #512,d3
	jra Lgc_rook_0_e
Lgc_rook_0_3:
	btst d0,d6
	jeq Lgc_rook_0
	movw #384,d3
	jra Lgc_rook_0_e
Lgc_rook_0_2:
	btst d0,d6
	jeq Lgc_rook_0
	movw #256,d3
	jra Lgc_rook_0_e
Lgc_rook_0_1:
	btst d0,d6
	jeq Lgc_rook_0
	movw #128,d3
Lgc_rook_0_e:
	movw d1,d4
	lslw #7,d4
	addw d1,d4
	addw d4,d3
	movl d3,(a1)+
	lslb #4,d0
	negw d0
	addw d5,d0
	addqw #4,d0
	movw d0,(a5)+
Lgc_rook_0:
	movw -4(a3),d0
	jne Lgc_rook_1_1
	movw -8(a3),d0
	jne Lgc_rook_1_2
	movw -12(a3),d0
	jne Lgc_rook_1_3
	movw -16(a3),d0
	jne Lgc_rook_1_4
	movw -20(a3),d0
	jne Lgc_rook_1_5
	movw -24(a3),d0
	jne Lgc_rook_1_6
	movw -28(a3),d0
	jne Lgc_rook_1_7
	jra Lgc_rook_1
Lgc_rook_1_7:
	btst d0,d6
	jeq Lgc_rook_1
	movw #-896,d3
	jra Lgc_rook_1_e
Lgc_rook_1_6:
	btst d0,d6
	jeq Lgc_rook_1
	movw #-768,d3
	jra Lgc_rook_1_e
Lgc_rook_1_5:
	btst d0,d6
	jeq Lgc_rook_1
	movw #-640,d3
	jra Lgc_rook_1_e
Lgc_rook_1_4:
	btst d0,d6
	jeq Lgc_rook_1
	movw #-512,d3
	jra Lgc_rook_1_e
Lgc_rook_1_3:
	btst d0,d6
	jeq Lgc_rook_1
	movw #-384,d3
	jra Lgc_rook_1_e
Lgc_rook_1_2:
	btst d0,d6
	jeq Lgc_rook_1
	movw #-256,d3
	jra Lgc_rook_1_e
Lgc_rook_1_1:
	btst d0,d6
	jeq Lgc_rook_1
	movw #-128,d3
Lgc_rook_1_e:
	movw d1,d4
	lslw #7,d4
	addw d1,d4
	addw d4,d3
	movl d3,(a1)+
	lslb #4,d0
	negw d0
	addw d5,d0
	addqw #4,d0
	movw d0,(a5)+
Lgc_rook_1:
	movw 64(a3),d0
	jne Lgc_rook_2_1
	movw 128(a3),d0
	jne Lgc_rook_2_2
	movw 192(a3),d0
	jne Lgc_rook_2_3
	movw 256(a3),d0
	jne Lgc_rook_2_4
	movw 320(a3),d0
	jne Lgc_rook_2_5
	movw 384(a3),d0
	jne Lgc_rook_2_6
	movw 448(a3),d0
	jne Lgc_rook_2_7
	jra Lgc_rook_2
Lgc_rook_2_7:
	btst d0,d6
	jeq Lgc_rook_2
	movw #14336,d3
	jra Lgc_rook_2_e
Lgc_rook_2_6:
	btst d0,d6
	jeq Lgc_rook_2
	movw #12288,d3
	jra Lgc_rook_2_e
Lgc_rook_2_5:
	btst d0,d6
	jeq Lgc_rook_2
	movw #10240,d3
	jra Lgc_rook_2_e
Lgc_rook_2_4:
	btst d0,d6
	jeq Lgc_rook_2
	movw #8192,d3
	jra Lgc_rook_2_e
Lgc_rook_2_3:
	btst d0,d6
	jeq Lgc_rook_2
	movw #6144,d3
	jra Lgc_rook_2_e
Lgc_rook_2_2:
	btst d0,d6
	jeq Lgc_rook_2
	movw #4096,d3
	jra Lgc_rook_2_e
Lgc_rook_2_1:
	btst d0,d6
	jeq Lgc_rook_2
	movw #2048,d3
Lgc_rook_2_e:
	movw d1,d4
	lslw #7,d4
	addw d1,d4
	addw d4,d3
	movl d3,(a1)+
	lslb #4,d0
	negw d0
	addw d5,d0
	addqw #4,d0
	movw d0,(a5)+
Lgc_rook_2:
	movw -64(a3),d0
	jne Lgc_rook_3_1
	movw -128(a3),d0
	jne Lgc_rook_3_2
	movw -192(a3),d0
	jne Lgc_rook_3_3
	movw -256(a3),d0
	jne Lgc_rook_3_4
	movw -320(a3),d0
	jne Lgc_rook_3_5
	movw -384(a3),d0
	jne Lgc_rook_3_6
	movw -448(a3),d0
	jne Lgc_rook_3_7
	jra Lgc_rook_3
Lgc_rook_3_7:
	btst d0,d6
	jeq Lgc_rook_3
	movw #-14336,d3
	jra Lgc_rook_3_e
Lgc_rook_3_6:
	btst d0,d6
	jeq Lgc_rook_3
	movw #-12288,d3
	jra Lgc_rook_3_e
Lgc_rook_3_5:
	btst d0,d6
	jeq Lgc_rook_3
	movw #-10240,d3
	jra Lgc_rook_3_e
Lgc_rook_3_4:
	btst d0,d6
	jeq Lgc_rook_3
	movw #-8192,d3
	jra Lgc_rook_3_e
Lgc_rook_3_3:
	btst d0,d6
	jeq Lgc_rook_3
	movw #-6144,d3
	jra Lgc_rook_3_e
Lgc_rook_3_2:
	btst d0,d6
	jeq Lgc_rook_3
	movw #-4096,d3
	jra Lgc_rook_3_e
Lgc_rook_3_1:
	btst d0,d6
	jeq Lgc_rook_3
	movw #-2048,d3
Lgc_rook_3_e:
	movw d1,d4
	lslw #7,d4
	addw d1,d4
	addw d4,d3
	movl d3,(a1)+
	lslb #4,d0
	negw d0
	addw d5,d0
	addqw #4,d0
	movw d0,(a5)+
Lgc_rook_3:
	dbra d7,Lgc_piece
	jra Lgc_done
Lgc_queen:
	movw 4(a3),d0
	jne Lgc_queen_0_1
	movw 8(a3),d0
	jne Lgc_queen_0_2
	movw 12(a3),d0
	jne Lgc_queen_0_3
	movw 16(a3),d0
	jne Lgc_queen_0_4
	movw 20(a3),d0
	jne Lgc_queen_0_5
	movw 24(a3),d0
	jne Lgc_queen_0_6
	movw 28(a3),d0
	jne Lgc_queen_0_7
	jra Lgc_queen_0
Lgc_queen_0_7:
	btst d0,d6
	jeq Lgc_queen_0
	movw #896,d3
	jra Lgc_queen_0_e
Lgc_queen_0_6:
	btst d0,d6
	jeq Lgc_queen_0
	movw #768,d3
	jra Lgc_queen_0_e
Lgc_queen_0_5:
	btst d0,d6
	jeq Lgc_queen_0
	movw #640,d3
	jra Lgc_queen_0_e
Lgc_queen_0_4:
	btst d0,d6
	jeq Lgc_queen_0
	movw #512,d3
	jra Lgc_queen_0_e
Lgc_queen_0_3:
	btst d0,d6
	jeq Lgc_queen_0
	movw #384,d3
	jra Lgc_queen_0_e
Lgc_queen_0_2:
	btst d0,d6
	jeq Lgc_queen_0
	movw #256,d3
	jra Lgc_queen_0_e
Lgc_queen_0_1:
	btst d0,d6
	jeq Lgc_queen_0
	movw #128,d3
Lgc_queen_0_e:
	movw d1,d4
	lslw #7,d4
	addw d1,d4
	addw d4,d3
	movl d3,(a1)+
	lslb #4,d0
	negw d0
	addw d5,d0
	addqw #5,d0
	movw d0,(a5)+
Lgc_queen_0:
	movw -4(a3),d0
	jne Lgc_queen_1_1
	movw -8(a3),d0
	jne Lgc_queen_1_2
	movw -12(a3),d0
	jne Lgc_queen_1_3
	movw -16(a3),d0
	jne Lgc_queen_1_4
	movw -20(a3),d0
	jne Lgc_queen_1_5
	movw -24(a3),d0
	jne Lgc_queen_1_6
	movw -28(a3),d0
	jne Lgc_queen_1_7
	jra Lgc_queen_1
Lgc_queen_1_7:
	btst d0,d6
	jeq Lgc_queen_1
	movw #-896,d3
	jra Lgc_queen_1_e
Lgc_queen_1_6:
	btst d0,d6
	jeq Lgc_queen_1
	movw #-768,d3
	jra Lgc_queen_1_e
Lgc_queen_1_5:
	btst d0,d6
	jeq Lgc_queen_1
	movw #-640,d3
	jra Lgc_queen_1_e
Lgc_queen_1_4:
	btst d0,d6
	jeq Lgc_queen_1
	movw #-512,d3
	jra Lgc_queen_1_e
Lgc_queen_1_3:
	btst d0,d6
	jeq Lgc_queen_1
	movw #-384,d3
	jra Lgc_queen_1_e
Lgc_queen_1_2:
	btst d0,d6
	jeq Lgc_queen_1
	movw #-256,d3
	jra Lgc_queen_1_e
Lgc_queen_1_1:
	btst d0,d6
	jeq Lgc_queen_1
	movw #-128,d3
Lgc_queen_1_e:
	movw d1,d4
	lslw #7,d4
	addw d1,d4
	addw d4,d3
	movl d3,(a1)+
	lslb #4,d0
	negw d0
	addw d5,d0
	addqw #5,d0
	movw d0,(a5)+
Lgc_queen_1:
	movw 64(a3),d0
	jne Lgc_queen_2_1
	movw 128(a3),d0
	jne Lgc_queen_2_2
	movw 192(a3),d0
	jne Lgc_queen_2_3
	movw 256(a3),d0
	jne Lgc_queen_2_4
	movw 320(a3),d0
	jne Lgc_queen_2_5
	movw 384(a3),d0
	jne Lgc_queen_2_6
	movw 448(a3),d0
	jne Lgc_queen_2_7
	jra Lgc_queen_2
Lgc_queen_2_7:
	btst d0,d6
	jeq Lgc_queen_2
	movw #14336,d3
	jra Lgc_queen_2_e
Lgc_queen_2_6:
	btst d0,d6
	jeq Lgc_queen_2
	movw #12288,d3
	jra Lgc_queen_2_e
Lgc_queen_2_5:
	btst d0,d6
	jeq Lgc_queen_2
	movw #10240,d3
	jra Lgc_queen_2_e
Lgc_queen_2_4:
	btst d0,d6
	jeq Lgc_queen_2
	movw #8192,d3
	jra Lgc_queen_2_e
Lgc_queen_2_3:
	btst d0,d6
	jeq Lgc_queen_2
	movw #6144,d3
	jra Lgc_queen_2_e
Lgc_queen_2_2:
	btst d0,d6
	jeq Lgc_queen_2
	movw #4096,d3
	jra Lgc_queen_2_e
Lgc_queen_2_1:
	btst d0,d6
	jeq Lgc_queen_2
	movw #2048,d3
Lgc_queen_2_e:
	movw d1,d4
	lslw #7,d4
	addw d1,d4
	addw d4,d3
	movl d3,(a1)+
	lslb #4,d0
	negw d0
	addw d5,d0
	addqw #5,d0
	movw d0,(a5)+
Lgc_queen_2:
	movw -64(a3),d0
	jne Lgc_queen_3_1
	movw -128(a3),d0
	jne Lgc_queen_3_2
	movw -192(a3),d0
	jne Lgc_queen_3_3
	movw -256(a3),d0
	jne Lgc_queen_3_4
	movw -320(a3),d0
	jne Lgc_queen_3_5
	movw -384(a3),d0
	jne Lgc_queen_3_6
	movw -448(a3),d0
	jne Lgc_queen_3_7
	jra Lgc_queen_3
Lgc_queen_3_7:
	btst d0,d6
	jeq Lgc_queen_3
	movw #-14336,d3
	jra Lgc_queen_3_e
Lgc_queen_3_6:
	btst d0,d6
	jeq Lgc_queen_3
	movw #-12288,d3
	jra Lgc_queen_3_e
Lgc_queen_3_5:
	btst d0,d6
	jeq Lgc_queen_3
	movw #-10240,d3
	jra Lgc_queen_3_e
Lgc_queen_3_4:
	btst d0,d6
	jeq Lgc_queen_3
	movw #-8192,d3
	jra Lgc_queen_3_e
Lgc_queen_3_3:
	btst d0,d6
	jeq Lgc_queen_3
	movw #-6144,d3
	jra Lgc_queen_3_e
Lgc_queen_3_2:
	btst d0,d6
	jeq Lgc_queen_3
	movw #-4096,d3
	jra Lgc_queen_3_e
Lgc_queen_3_1:
	btst d0,d6
	jeq Lgc_queen_3
	movw #-2048,d3
Lgc_queen_3_e:
	movw d1,d4
	lslw #7,d4
	addw d1,d4
	addw d4,d3
	movl d3,(a1)+
	lslb #4,d0
	negw d0
	addw d5,d0
	addqw #5,d0
	movw d0,(a5)+
Lgc_queen_3:
	movw 60(a3),d0
	jne Lgc_queen_4_1
	movw 120(a3),d0
	jne Lgc_queen_4_2
	movw 180(a3),d0
	jne Lgc_queen_4_3
	movw 240(a3),d0
	jne Lgc_queen_4_4
	movw 300(a3),d0
	jne Lgc_queen_4_5
	movw 360(a3),d0
	jne Lgc_queen_4_6
	movw 420(a3),d0
	jne Lgc_queen_4_7
	jra Lgc_queen_4
Lgc_queen_4_7:
	btst d0,d6
	jeq Lgc_queen_4
	movw #13440,d3
	jra Lgc_queen_4_e
Lgc_queen_4_6:
	btst d0,d6
	jeq Lgc_queen_4
	movw #11520,d3
	jra Lgc_queen_4_e
Lgc_queen_4_5:
	btst d0,d6
	jeq Lgc_queen_4
	movw #9600,d3
	jra Lgc_queen_4_e
Lgc_queen_4_4:
	btst d0,d6
	jeq Lgc_queen_4
	movw #7680,d3
	jra Lgc_queen_4_e
Lgc_queen_4_3:
	btst d0,d6
	jeq Lgc_queen_4
	movw #5760,d3
	jra Lgc_queen_4_e
Lgc_queen_4_2:
	btst d0,d6
	jeq Lgc_queen_4
	movw #3840,d3
	jra Lgc_queen_4_e
Lgc_queen_4_1:
	btst d0,d6
	jeq Lgc_queen_4
	movw #1920,d3
Lgc_queen_4_e:
	movw d1,d4
	lslw #7,d4
	addw d1,d4
	addw d4,d3
	movl d3,(a1)+
	lslb #4,d0
	negw d0
	addw d5,d0
	addqw #5,d0
	movw d0,(a5)+
Lgc_queen_4:
	movw -60(a3),d0
	jne Lgc_queen_5_1
	movw -120(a3),d0
	jne Lgc_queen_5_2
	movw -180(a3),d0
	jne Lgc_queen_5_3
	movw -240(a3),d0
	jne Lgc_queen_5_4
	movw -300(a3),d0
	jne Lgc_queen_5_5
	movw -360(a3),d0
	jne Lgc_queen_5_6
	movw -420(a3),d0
	jne Lgc_queen_5_7
	jra Lgc_queen_5
Lgc_queen_5_7:
	btst d0,d6
	jeq Lgc_queen_5
	movw #-13440,d3
	jra Lgc_queen_5_e
Lgc_queen_5_6:
	btst d0,d6
	jeq Lgc_queen_5
	movw #-11520,d3
	jra Lgc_queen_5_e
Lgc_queen_5_5:
	btst d0,d6
	jeq Lgc_queen_5
	movw #-9600,d3
	jra Lgc_queen_5_e
Lgc_queen_5_4:
	btst d0,d6
	jeq Lgc_queen_5
	movw #-7680,d3
	jra Lgc_queen_5_e
Lgc_queen_5_3:
	btst d0,d6
	jeq Lgc_queen_5
	movw #-5760,d3
	jra Lgc_queen_5_e
Lgc_queen_5_2:
	btst d0,d6
	jeq Lgc_queen_5
	movw #-3840,d3
	jra Lgc_queen_5_e
Lgc_queen_5_1:
	btst d0,d6
	jeq Lgc_queen_5
	movw #-1920,d3
Lgc_queen_5_e:
	movw d1,d4
	lslw #7,d4
	addw d1,d4
	addw d4,d3
	movl d3,(a1)+
	lslb #4,d0
	negw d0
	addw d5,d0
	addqw #5,d0
	movw d0,(a5)+
Lgc_queen_5:
	movw 68(a3),d0
	jne Lgc_queen_6_1
	movw 136(a3),d0
	jne Lgc_queen_6_2
	movw 204(a3),d0
	jne Lgc_queen_6_3
	movw 272(a3),d0
	jne Lgc_queen_6_4
	movw 340(a3),d0
	jne Lgc_queen_6_5
	movw 408(a3),d0
	jne Lgc_queen_6_6
	movw 476(a3),d0
	jne Lgc_queen_6_7
	jra Lgc_queen_6
Lgc_queen_6_7:
	btst d0,d6
	jeq Lgc_queen_6
	movw #15232,d3
	jra Lgc_queen_6_e
Lgc_queen_6_6:
	btst d0,d6
	jeq Lgc_queen_6
	movw #13056,d3
	jra Lgc_queen_6_e
Lgc_queen_6_5:
	btst d0,d6
	jeq Lgc_queen_6
	movw #10880,d3
	jra Lgc_queen_6_e
Lgc_queen_6_4:
	btst d0,d6
	jeq Lgc_queen_6
	movw #8704,d3
	jra Lgc_queen_6_e
Lgc_queen_6_3:
	btst d0,d6
	jeq Lgc_queen_6
	movw #6528,d3
	jra Lgc_queen_6_e
Lgc_queen_6_2:
	btst d0,d6
	jeq Lgc_queen_6
	movw #4352,d3
	jra Lgc_queen_6_e
Lgc_queen_6_1:
	btst d0,d6
	jeq Lgc_queen_6
	movw #2176,d3
Lgc_queen_6_e:
	movw d1,d4
	lslw #7,d4
	addw d1,d4
	addw d4,d3
	movl d3,(a1)+
	lslb #4,d0
	negw d0
	addw d5,d0
	addqw #5,d0
	movw d0,(a5)+
Lgc_queen_6:
	movw -68(a3),d0
	jne Lgc_queen_7_1
	movw -136(a3),d0
	jne Lgc_queen_7_2
	movw -204(a3),d0
	jne Lgc_queen_7_3
	movw -272(a3),d0
	jne Lgc_queen_7_4
	movw -340(a3),d0
	jne Lgc_queen_7_5
	movw -408(a3),d0
	jne Lgc_queen_7_6
	movw -476(a3),d0
	jne Lgc_queen_7_7
	jra Lgc_queen_7
Lgc_queen_7_7:
	btst d0,d6
	jeq Lgc_queen_7
	movw #-15232,d3
	jra Lgc_queen_7_e
Lgc_queen_7_6:
	btst d0,d6
	jeq Lgc_queen_7
	movw #-13056,d3
	jra Lgc_queen_7_e
Lgc_queen_7_5:
	btst d0,d6
	jeq Lgc_queen_7
	movw #-10880,d3
	jra Lgc_queen_7_e
Lgc_queen_7_4:
	btst d0,d6
	jeq Lgc_queen_7
	movw #-8704,d3
	jra Lgc_queen_7_e
Lgc_queen_7_3:
	btst d0,d6
	jeq Lgc_queen_7
	movw #-6528,d3
	jra Lgc_queen_7_e
Lgc_queen_7_2:
	btst d0,d6
	jeq Lgc_queen_7
	movw #-4352,d3
	jra Lgc_queen_7_e
Lgc_queen_7_1:
	btst d0,d6
	jeq Lgc_queen_7
	movw #-2176,d3
Lgc_queen_7_e:
	movw d1,d4
	lslw #7,d4
	addw d1,d4
	addw d4,d3
	movl d3,(a1)+
	lslb #4,d0
	negw d0
	addw d5,d0
	addqw #5,d0
	movw d0,(a5)+
Lgc_queen_7:
	dbra d7,Lgc_piece
	jra Lgc_done
