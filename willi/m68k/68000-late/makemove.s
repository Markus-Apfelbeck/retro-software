| Written for the 68000 by m68k/gen/native000.py (gen_asm68k.py); do not edit.
| make_move_68k(b, m), unmake_move_68k(b): board.c make_move_c() and unmake_move_c(); en passant
| and promotion go to the C. In castling the rook goes first, then the king as with any other move.
| Register entries _make_move_68k_r (a4 the board, a3 its squares, d0 the move) and _unmake_move_68k_r
| (a4, a3); d0-d3, a0-a2 changed, nothing saved: the state goes from the board to the undo record and back
| from memory to memory, five long words (castle to key_hi). For programs with WILLI_LATE_SUMS: the sums of
| the hand-set evaluation are not kept, and count[EMPTY] holds the place of the next undo record.
| The undo record holds of the rest only what the move changes (after castling all of it), and unmake reads no more:
|   phase       if the move captures;
|   pkey        if a pawn moves or is captured;
|   rook_files  of a colour, if its rook moves (castling with it) or is captured.
| A right to castle is lost only with a move of the king or the rook or the capture of the rook, so only they
| ask for it (set_fen() admits no right without its king and rook at home).
| There is a copy for each colour: the offsets of the lists are constants in it.
	.text
	.align 1
	.globl _make_move_68k
	.globl _make_move_68k_r
_make_move_68k:
	moveml #<a2,a3,a4,d2,d3>,-(a7)
	movl 24(a7),a4
	movl 28(a7),d0
	lea 192(a4),a3
	jbsr _make_move_68k_r
	moveml (a7)+,#<a2,a3,a4,d2,d3>
	rts
	.globl _unmake_move_68k
	.globl _unmake_move_68k_r
_unmake_move_68k:
	moveml #<a2,a3,a4,d2,d3>,-(a7)
	movl 24(a7),a4
	lea 192(a4),a3
	jbsr _unmake_move_68k_r
	moveml (a7)+,#<a2,a3,a4,d2,d3>
	rts
Lmk_c:
	movl d0,-(a7)
	movl a4,-(a7)
	jsr _make_move_c
	addqw #8,a7
	rts
_make_move_68k_r:
	movl d0,d3
	andl #0x3fc000,d3
	jne Lmk_flags
	movl a4,a2
	addl 1608(a4),a2
	addw #60,1610(a4)
	addqw #1,1674(a4)
	movl d0,(a2)+
	clrl (a2)+
	addqw #4,a2
	lea 1560(a4),a0
	movl (a0)+,(a2)+
	movl (a0)+,(a2)+
	movl (a0)+,(a2)+
	movl (a0)+,(a2)+
	movl (a0)+,(a2)+
	cmpw #127,1566(a4)
	jeq Lmk_q0
	jbsr Lmk_noep
Lmk_q0:
	moveq #127,d1
	andw d0,d1
	addw d1,d1
	addw d1,d1
	movl d0,d2
	lsrw #5,d2
	andw #0x1fc,d2
Lmk_q1:
	movw 2(a3,d1),d0
	clrw 2(a3,d1)
	movw d0,2(a3,d2)
	lea 1050(a4),a1
	movw 0(a1,d1),d3
	movw d3,0(a1,d2)
	addw d3,d3
	addw d3,d3
	addqw #1,1570(a4)
	bchg #0,899(a4)
	jne Lmk_qb
Lmk_qw:
	lea 914(a4),a0
	addl d3,a0
	movl d2,d3
	lsrw #2,d3
	movw d3,(a0)
	.word 0x13c,0x52
	jne Lmk_sw
Lmk_jw:
	rorw #5,d0
	lea _piece_sq,a1
	addl d0,a1
	addw d2,d2
	addw d2,d2
	lea 0(a1,d2),a2
	addw d1,d1
	addw d1,d1
	addl d1,a1
	lea 1572(a4),a0
	movl (a1)+,d0
	movl (a2)+,d1
	eorl d1,d0
	movl _z_side_lo,d1
	eorl d1,d0
	eorl d0,(a0)+
	movl (a1)+,d0
	movl (a2)+,d1
	eorl d1,d0
	movl _z_side_hi,d1
	eorl d1,d0
	eorl d0,(a0)+
	rts
Lmk_sw:
	btst #2,d0
	jeq Lmk_pw
	movl d3,a1
	btst #1,d0
	jne Lmk_swk
	movl 1600(a4),20(a2)
	lea Lmk_nib,a0
	moveq #28,d3
	andw d2,d3
	movl 0(a0,d3),d3
	addl d3,1600(a4)
	moveq #28,d3
	andw d1,d3
	movl 0(a0,d3),d3
	subl d3,1600(a4)
	jra Lmk_swr
Lmk_swk:
	movw d2,d3
	lsrw #2,d3
	movw d3,906(a4)
Lmk_swr:
	movl a1,d3
	tstw 1562(a4)
	jeq Lmk_jw
	jbsr Lmk_rights
	jra Lmk_jw
Lmk_pw:
	clrw 1570(a4)
	movl 1592(a4),12(a2)
	movl 1596(a4),16(a2)
	btst #4,-31(a2)
	jne Lmk_dw
Lmk_ew:
	rorw #5,d0
	lea _piece_sq,a1
	addl d0,a1
	addw d2,d2
	addw d2,d2
	lea 0(a1,d2),a2
	addw d1,d1
	addw d1,d1
	addl d1,a1
	lea 1572(a4),a0
	movl (a1)+,d0
	movl (a2)+,d1
	eorl d1,d0
	eorl d0,1592(a4)
	movl _z_side_lo,d1
	eorl d1,d0
	eorl d0,(a0)+
	movl (a1)+,d0
	movl (a2)+,d1
	eorl d1,d0
	eorl d0,1596(a4)
	movl _z_side_hi,d1
	eorl d1,d0
	eorl d0,(a0)+
	rts
Lmk_dw:
	movl d1,d3
	addw d2,d3
	lsrw #3,d3
	movw d3,1566(a4)
	movl d0,a2
	jbsr Lmk_epkey
	movl a2,d0
	jra Lmk_ew
Lmk_qb:
	addqw #1,902(a4)
	lea 978(a4),a0
	addl d3,a0
	movl d2,d3
	lsrw #2,d3
	movw d3,(a0)
	.word 0x13c,0x52
	jne Lmk_sb
Lmk_jb:
	rorw #5,d0
	lea _piece_sq,a1
	addl d0,a1
	addw d2,d2
	addw d2,d2
	lea 0(a1,d2),a2
	addw d1,d1
	addw d1,d1
	addl d1,a1
	lea 1572(a4),a0
	movl (a1)+,d0
	movl (a2)+,d1
	eorl d1,d0
	movl _z_side_lo,d1
	eorl d1,d0
	eorl d0,(a0)+
	movl (a1)+,d0
	movl (a2)+,d1
	eorl d1,d0
	movl _z_side_hi,d1
	eorl d1,d0
	eorl d0,(a0)+
	rts
Lmk_sb:
	btst #2,d0
	jeq Lmk_pb
	movl d3,a1
	btst #1,d0
	jne Lmk_sbk
	movl 1604(a4),24(a2)
	lea Lmk_nib,a0
	moveq #28,d3
	andw d2,d3
	movl 0(a0,d3),d3
	addl d3,1604(a4)
	moveq #28,d3
	andw d1,d3
	movl 0(a0,d3),d3
	subl d3,1604(a4)
	jra Lmk_sbr
Lmk_sbk:
	movw d2,d3
	lsrw #2,d3
	movw d3,910(a4)
Lmk_sbr:
	movl a1,d3
	tstw 1562(a4)
	jeq Lmk_jb
	jbsr Lmk_rights
	jra Lmk_jb
Lmk_pb:
	clrw 1570(a4)
	movl 1592(a4),12(a2)
	movl 1596(a4),16(a2)
	btst #4,-31(a2)
	jne Lmk_db
Lmk_eb:
	rorw #5,d0
	lea _piece_sq,a1
	addl d0,a1
	addw d2,d2
	addw d2,d2
	lea 0(a1,d2),a2
	addw d1,d1
	addw d1,d1
	addl d1,a1
	lea 1572(a4),a0
	movl (a1)+,d0
	movl (a2)+,d1
	eorl d1,d0
	eorl d0,1592(a4)
	movl _z_side_lo,d1
	eorl d1,d0
	eorl d0,(a0)+
	movl (a1)+,d0
	movl (a2)+,d1
	eorl d1,d0
	eorl d0,1596(a4)
	movl _z_side_hi,d1
	eorl d1,d0
	eorl d0,(a0)+
	rts
Lmk_db:
	movl d1,d3
	addw d2,d3
	lsrw #3,d3
	movw d3,1566(a4)
	movl d0,a2
	jbsr Lmk_epkey
	movl a2,d0
	jra Lmk_eb
Lmk_flags:
	cmpl #0x20000,d3
	jeq Lmk_cap
	cmpl #0x80000,d3
	jeq Lmk_castle
	cmpl #0x100000,d3
	jne Lmk_c
	movl a4,a2
	addl 1608(a4),a2
	addw #60,1610(a4)
	addqw #1,1674(a4)
	movl d0,(a2)+
	clrl (a2)+
	addqw #4,a2
	lea 1560(a4),a0
	movl (a0)+,(a2)+
	movl (a0)+,(a2)+
	movl (a0)+,(a2)+
	movl (a0)+,(a2)+
	movl (a0)+,(a2)+
	cmpw #127,1566(a4)
	jeq Lmk_d0
	jbsr Lmk_noep
Lmk_d0:
	moveq #127,d1
	andw d0,d1
	addw d1,d1
	addw d1,d1
	moveq #0,d2
	movw d0,d2
	lsrw #5,d2
	andw #0x1fc,d2
	moveq #0,d0
	moveq #0,d3
	jra Lmk_q1
| castling: the rook (its place in the list, rook_files, the key), then the king by the way of a quiet move
Lmk_castle:
	movl a4,a2
	addl 1608(a4),a2
	addw #60,1610(a4)
	addqw #1,1674(a4)
	movl d0,(a2)+
	clrl (a2)+
	addqw #4,a2
	lea 1560(a4),a0
	movl (a0)+,(a2)+
	movl (a0)+,(a2)+
	movl (a0)+,(a2)+
	movl (a0)+,(a2)+
	movl (a0)+,(a2)+
	cmpw #127,1566(a4)
	jeq Lmk_k0
	jbsr Lmk_noep
Lmk_k0:
	lea 1588(a4),a0
	movl (a0)+,8(a2)
	movl (a0)+,12(a2)
	movl (a0)+,16(a2)
	movl (a0)+,20(a2)
	movl (a0)+,24(a2)
	moveq #127,d1
	andw d0,d1
	addw d1,d1
	addw d1,d1
	moveq #0,d2
	movw d0,d2
	lsrw #5,d2
	andw #0x1fc,d2
	cmpw d1,d2
	jcs Lmk_long
	movw d1,d2
	addqw #4,d2
	addw #12,d1
	jra Lmk_rook
Lmk_long:
	movw d1,d2
	subqw #4,d2
	subw #16,d1
Lmk_rook:
	lea 1050(a4),a1
	moveq #0,d3
	movw 0(a1,d1),d3
	movw d3,0(a1,d2)
	addw d3,d3
	addw d3,d3
	tstb 899(a4)
	jne Lmk_kb
	lea 914(a4),a0
	lea 1600(a4),a1
	jra Lmk_k1
Lmk_kb:
	lea 978(a4),a0
	lea 1604(a4),a1
Lmk_k1:
	addl d3,a0
	movl d2,d3
	lsrw #2,d3
	movw d3,(a0)
	lea Lmk_nib,a0
	moveq #28,d3
	andw d2,d3
	movl 0(a0,d3),d3
	addl d3,(a1)
	moveq #28,d3
	andw d1,d3
	movl 0(a0,d3),d3
	subl d3,(a1)
	moveq #0,d3
	movw 2(a3,d1),d3
	clrw 2(a3,d1)
	movw d3,2(a3,d2)
	rorw #5,d3
	lea _piece_sq,a0
	addl d3,a0
	addw d1,d1
	addw d1,d1
	addw d2,d2
	addw d2,d2
	lea 0(a0,d1),a1
	addl d2,a0
	movl (a1)+,d3
	movl (a0)+,d0
	eorl d0,d3
	eorl d3,1572(a4)
	movl (a1)+,d3
	movl (a0)+,d0
	eorl d0,d3
	eorl d3,1576(a4)
	movl -32(a2),d0
	jra Lmk_d0
Lmk_cap:
	movl a4,a2
	addl 1608(a4),a2
	addw #60,1610(a4)
	addqw #1,1674(a4)
	movl d0,(a2)+
	clrl (a2)+
	addqw #4,a2
	lea 1560(a4),a0
	movl (a0)+,(a2)+
	movl (a0)+,(a2)+
	movl (a0)+,(a2)+
	movl (a0)+,(a2)+
	movl (a0)+,(a2)+
	cmpw #127,1566(a4)
	jeq Lmk_c0
	jbsr Lmk_noep
Lmk_c0:
	moveq #0,d2
	movw d0,d2
	lsrw #5,d2
	andw #0x1fc,d2
	moveq #0,d3
	movw 2(a3,d2),d3
	movw d3,-26(a2)
	lea 1050(a4),a1
	moveq #0,d0
	movw 0(a1,d2),d0
	movl d0,-24(a2)
	movl 1588(a4),8(a2)
	clrw 1570(a4)
	bchg #0,899(a4)
	jne Lmk_cb
Lmk_cw:
	moveq #0,d1
	movw 1046(a4),d1
	subqw #1,d1
	movw d1,1046(a4)
	addw d1,d1
	addw d1,d1
	lea 978(a4),a0
	movw 0(a0,d1),d1
	addw d0,d0
	addw d0,d0
	movw d1,0(a0,d0)
	addw d1,d1
	addw d1,d1
	movw -22(a2),0(a1,d1)
	.word 0x73c,0x12
	jne Lmk_vw
Lmk_ww:
	addw d3,d3
	addw d3,d3
	lea 1610(a4),a0
	subqw #1,0(a0,d3)
	lea _phase_weight_of,a0
	movw 2(a0,d3),d1
	subw d1,1590(a4)
Lmk_xw:
	moveq #127,d1
	andw -30(a2),d1
	addw d1,d1
	addw d1,d1
	movw 2(a3,d1),d0
	clrw 2(a3,d1)
	movw d0,2(a3,d2)
	moveq #0,d3
	movw 0(a1,d1),d3
	movw d3,0(a1,d2)
	addw d3,d3
	addw d3,d3
	lea 914(a4),a0
	addl d3,a0
	movl d2,d3
	lsrw #2,d3
	movw d3,(a0)
	moveq #0,d3
	movw -26(a2),d3
	rorw #5,d3
	.word 0x13c,0x52
	jne Lmk_tw
Lmk_yw:
	rorw #5,d0
	subl d0,d3
	lea _piece_sq,a1
	addl d0,a1
	addw d2,d2
	addw d2,d2
	lea 0(a1,d2),a2
	addw d1,d1
	addw d1,d1
	addl d1,a1
	lea 1572(a4),a0
	movl (a1)+,d0
	movl (a2)+,d1
	eorl d1,d0
	movl -4(a2,d3),d1
	eorl d1,d0
	movl _z_side_lo,d1
	eorl d1,d0
	eorl d0,(a0)+
	movl (a1)+,d0
	movl (a2)+,d1
	eorl d1,d0
	movl -4(a2,d3),d1
	eorl d1,d0
	movl _z_side_hi,d1
	eorl d1,d0
	eorl d0,(a0)+
	rts
Lmk_vw:
	btst #2,d3
	jne Lmk_vrw
	movl 1592(a4),12(a2)
	movl 1596(a4),16(a2)
	lea _piece_sq+18432,a0
	movl d2,d1
	addw d1,d1
	addw d1,d1
	addl d1,a0
	movl (a0)+,d0
	eorl d0,1592(a4)
	movl (a0),d0
	eorl d0,1596(a4)
	subqw #1,1646(a4)
	moveq #0,d0
	jra Lmk_xw
Lmk_vrw:
	movl 1604(a4),24(a2)
	moveq #28,d0
	andw d2,d0
	lea Lmk_nib,a0
	movl 0(a0,d0),d0
	subl d0,1604(a4)
	moveq #0,d0
	tstw 1562(a4)
	jeq Lmk_ww
	movl d2,d1
	jbsr Lmk_rights
	lea 1050(a4),a1
	jra Lmk_ww
Lmk_tw:
	btst #2,d0
	jeq Lmk_uw
	movl d3,a1
	btst #1,d0
	jne Lmk_twk
	movl 1600(a4),20(a2)
	lea Lmk_nib,a0
	moveq #28,d3
	andw d2,d3
	movl 0(a0,d3),d3
	addl d3,1600(a4)
	moveq #28,d3
	andw d1,d3
	movl 0(a0,d3),d3
	subl d3,1600(a4)
	jra Lmk_twr
Lmk_twk:
	movw d2,d3
	lsrw #2,d3
	movw d3,906(a4)
Lmk_twr:
	movl a1,d3
	tstw 1562(a4)
	jeq Lmk_yw
	jbsr Lmk_rights
	jra Lmk_yw
Lmk_uw:
	cmpw #9,-26(a2)
	jeq Lmk_uuw
	movl 1592(a4),12(a2)
	movl 1596(a4),16(a2)
Lmk_uuw:
	movl d3,-(a7)
	lea _piece_sq+2048,a0
	movl d2,d3
	addw d3,d3
	addw d3,d3
	lea 0(a0,d3),a1
	movl d1,d3
	addw d3,d3
	addw d3,d3
	addl d3,a0
	movl (a0)+,d3
	eorl d3,1592(a4)
	movl (a1)+,d3
	eorl d3,1592(a4)
	movl (a0)+,d3
	eorl d3,1596(a4)
	movl (a1)+,d3
	eorl d3,1596(a4)
	movl (a7)+,d3
	jra Lmk_yw
Lmk_cb:
	addqw #1,902(a4)
	moveq #0,d1
	movw 1042(a4),d1
	subqw #1,d1
	movw d1,1042(a4)
	addw d1,d1
	addw d1,d1
	lea 914(a4),a0
	movw 0(a0,d1),d1
	addw d0,d0
	addw d0,d0
	movw d1,0(a0,d0)
	addw d1,d1
	addw d1,d1
	movw -22(a2),0(a1,d1)
	.word 0x73c,0x12
	jne Lmk_vb
Lmk_wb:
	addw d3,d3
	addw d3,d3
	lea 1610(a4),a0
	subqw #1,0(a0,d3)
	lea _phase_weight_of,a0
	movw 2(a0,d3),d1
	subw d1,1590(a4)
Lmk_xb:
	moveq #127,d1
	andw -30(a2),d1
	addw d1,d1
	addw d1,d1
	movw 2(a3,d1),d0
	clrw 2(a3,d1)
	movw d0,2(a3,d2)
	moveq #0,d3
	movw 0(a1,d1),d3
	movw d3,0(a1,d2)
	addw d3,d3
	addw d3,d3
	lea 978(a4),a0
	addl d3,a0
	movl d2,d3
	lsrw #2,d3
	movw d3,(a0)
	moveq #0,d3
	movw -26(a2),d3
	rorw #5,d3
	.word 0x13c,0x52
	jne Lmk_tb
Lmk_yb:
	rorw #5,d0
	subl d0,d3
	lea _piece_sq,a1
	addl d0,a1
	addw d2,d2
	addw d2,d2
	lea 0(a1,d2),a2
	addw d1,d1
	addw d1,d1
	addl d1,a1
	lea 1572(a4),a0
	movl (a1)+,d0
	movl (a2)+,d1
	eorl d1,d0
	movl -4(a2,d3),d1
	eorl d1,d0
	movl _z_side_lo,d1
	eorl d1,d0
	eorl d0,(a0)+
	movl (a1)+,d0
	movl (a2)+,d1
	eorl d1,d0
	movl -4(a2,d3),d1
	eorl d1,d0
	movl _z_side_hi,d1
	eorl d1,d0
	eorl d0,(a0)+
	rts
Lmk_vb:
	btst #2,d3
	jne Lmk_vrb
	movl 1592(a4),12(a2)
	movl 1596(a4),16(a2)
	lea _piece_sq+2048,a0
	movl d2,d1
	addw d1,d1
	addw d1,d1
	addl d1,a0
	movl (a0)+,d0
	eorl d0,1592(a4)
	movl (a0),d0
	eorl d0,1596(a4)
	subqw #1,1614(a4)
	moveq #0,d0
	jra Lmk_xb
Lmk_vrb:
	movl 1600(a4),20(a2)
	moveq #28,d0
	andw d2,d0
	lea Lmk_nib,a0
	movl 0(a0,d0),d0
	subl d0,1600(a4)
	moveq #0,d0
	tstw 1562(a4)
	jeq Lmk_wb
	movl d2,d1
	jbsr Lmk_rights
	lea 1050(a4),a1
	jra Lmk_wb
Lmk_tb:
	btst #2,d0
	jeq Lmk_ub
	movl d3,a1
	btst #1,d0
	jne Lmk_tbk
	movl 1604(a4),24(a2)
	lea Lmk_nib,a0
	moveq #28,d3
	andw d2,d3
	movl 0(a0,d3),d3
	addl d3,1604(a4)
	moveq #28,d3
	andw d1,d3
	movl 0(a0,d3),d3
	subl d3,1604(a4)
	jra Lmk_tbr
Lmk_tbk:
	movw d2,d3
	lsrw #2,d3
	movw d3,910(a4)
Lmk_tbr:
	movl a1,d3
	tstw 1562(a4)
	jeq Lmk_yb
	jbsr Lmk_rights
	jra Lmk_yb
Lmk_ub:
	cmpw #1,-26(a2)
	jeq Lmk_uub
	movl 1592(a4),12(a2)
	movl 1596(a4),16(a2)
Lmk_uub:
	movl d3,-(a7)
	lea _piece_sq+18432,a0
	movl d2,d3
	addw d3,d3
	addw d3,d3
	lea 0(a0,d3),a1
	movl d1,d3
	addw d3,d3
	addw d3,d3
	addl d3,a0
	movl (a0)+,d3
	eorl d3,1592(a4)
	movl (a1)+,d3
	eorl d3,1592(a4)
	movl (a0)+,d3
	eorl d3,1596(a4)
	movl (a1)+,d3
	eorl d3,1596(a4)
	movl (a7)+,d3
	jra Lmk_yb
| the en-passant square of the last move goes, with its key; d0 kept
Lmk_noep:
	moveq #0,d3
	movw 1566(a4),d3
	movw #127,1566(a4)
	movl d0,a1
	jbsr Lmk_epkey
	movl a1,d0
	moveq #0,d3
	rts
| the key of the en-passant file of square d3; d0, d3, a0 changed
Lmk_epkey:
	andw #7,d3
	addw d3,d3
	addw d3,d3
	lea _z_ep_lo,a0
	movl 0(a0,d3),d0
	eorl d0,1572(a4)
	lea _z_ep_hi,a0
	movl 0(a0,d3),d0
	eorl d0,1576(a4)
	rts
| the rights to castle after a move between the squares d1 and d2 (times 4), with their keys; a0, a1 changed
Lmk_rights:
	movl d3,-(a7)
	lea _castle_mask,a0
	moveq #0,d3
	movw 1562(a4),d3
	andw 2(a0,d1),d3
	andw 2(a0,d2),d3
	cmpw 1562(a4),d3
	jeq Lmk_same
	movl d0,-(a7)
	movl d1,-(a7)
	moveq #0,d1
	movw 1562(a4),d1
	movw d3,1562(a4)
	addw d1,d1
	addw d1,d1
	addw d3,d3
	addw d3,d3
	lea _z_castle_lo,a0
	movl 0(a0,d1),d0
	eorl d0,1572(a4)
	movl 0(a0,d3),d0
	eorl d0,1572(a4)
	lea _z_castle_hi,a0
	movl 0(a0,d1),d0
	eorl d0,1576(a4)
	movl 0(a0,d3),d0
	eorl d0,1576(a4)
	movl (a7)+,d1
	movl (a7)+,d0
Lmk_same:
	movl (a7)+,d3
	rts
| 1 << 4 * file: a rook in rook_files
Lmk_nib:
	.word 0x0,0x1
	.word 0x0,0x10
	.word 0x0,0x100
	.word 0x0,0x1000
	.word 0x1,0x0
	.word 0x10,0x0
	.word 0x100,0x0
	.word 0x1000,0x0
Lum_c:
	addw #60,1610(a4)
	movl a4,-(a7)
	jsr _unmake_move_c
	addqw #4,a7
	rts
_unmake_move_68k_r:
	subw #60,1610(a4)
	movl a4,a2
	addl 1608(a4),a2
	movl (a2)+,d0
	movl d0,d3
	andl #0x3fc000,d3
	jne Lum_flags
	subqw #1,1674(a4)
	moveq #127,d1
	andw d0,d1
	addw d1,d1
	addw d1,d1
	movl d0,d2
	lsrw #5,d2
	andw #0x1fc,d2
Lum_q1:
	movw 2(a3,d2),d0
	clrw 2(a3,d2)
	movw d0,2(a3,d1)
	lea 1050(a4),a1
	movw 0(a1,d2),d3
	movw d3,0(a1,d1)
	addw d3,d3
	addw d3,d3
	lsrw #2,d1
	bchg #0,899(a4)
	jeq Lum_qb
Lum_qw:
	lea 914(a4),a0
	movw d1,0(a0,d3)
	.word 0x13c,0x52
	jne Lum_sw
Lum_jw:
	addqw #8,a2
	lea 1560(a4),a0
	movl (a2)+,(a0)+
	movl (a2)+,(a0)+
	movl (a2)+,(a0)+
	movl (a2)+,(a0)+
	movl (a2)+,(a0)+
	rts
Lum_sw:
	btst #2,d0
	jne Lum_swr
	movl 40(a2),1592(a4)
	movl 44(a2),1596(a4)
	jra Lum_jw
Lum_swr:
	btst #1,d0
	jne Lum_swk
	movl 48(a2),1600(a4)
	jra Lum_jw
Lum_swk:
	movw d1,906(a4)
	jra Lum_jw
Lum_qb:
	subqw #1,902(a4)
	lea 978(a4),a0
	movw d1,0(a0,d3)
	.word 0x13c,0x52
	jne Lum_sb
Lum_jb:
	addqw #8,a2
	lea 1560(a4),a0
	movl (a2)+,(a0)+
	movl (a2)+,(a0)+
	movl (a2)+,(a0)+
	movl (a2)+,(a0)+
	movl (a2)+,(a0)+
	rts
Lum_sb:
	btst #2,d0
	jne Lum_sbr
	movl 40(a2),1592(a4)
	movl 44(a2),1596(a4)
	jra Lum_jb
Lum_sbr:
	btst #1,d0
	jne Lum_sbk
	movl 52(a2),1604(a4)
	jra Lum_jb
Lum_sbk:
	movw d1,910(a4)
	jra Lum_jb
Lum_flags:
	cmpl #0x20000,d3
	jeq Lum_cap
	cmpl #0x80000,d3
	jeq Lum_castle
	cmpl #0x100000,d3
	jne Lum_c
	subqw #1,1674(a4)
	moveq #127,d1
	andw d0,d1
	addw d1,d1
	addw d1,d1
	moveq #0,d2
	movw d0,d2
	lsrw #5,d2
	andw #0x1fc,d2
	moveq #0,d3
	jra Lum_q1
Lum_castle:
	subqw #1,1674(a4)
	moveq #127,d1
	andw d0,d1
	addw d1,d1
	addw d1,d1
	moveq #0,d2
	movw d0,d2
	lsrw #5,d2
	andw #0x1fc,d2
	cmpw d1,d2
	jcs Lum_long
	movw d1,d2
	addqw #4,d2
	addw #12,d1
	jra Lum_rook
Lum_long:
	movw d1,d2
	subqw #4,d2
	subw #16,d1
Lum_rook:
	movw 2(a3,d2),d3
	clrw 2(a3,d2)
	movw d3,2(a3,d1)
	lea 1050(a4),a1
	moveq #0,d3
	movw 0(a1,d2),d3
	movw d3,0(a1,d1)
	addw d3,d3
	addw d3,d3
	lsrw #2,d1
	tstb 899(a4)
	jeq Lum_kb
	lea 914(a4),a0
	movl 48(a2),1600(a4)
	jra Lum_k1
Lum_kb:
	lea 978(a4),a0
	movl 52(a2),1604(a4)
Lum_k1:
	movw d1,0(a0,d3)
	movl -4(a2),d0
	moveq #127,d1
	andw d0,d1
	addw d1,d1
	addw d1,d1
	moveq #0,d2
	movw d0,d2
	lsrw #5,d2
	andw #0x1fc,d2
	moveq #0,d3
	jra Lum_q1
Lum_cap:
	subqw #1,1674(a4)
	moveq #127,d1
	andw d0,d1
	addw d1,d1
	addw d1,d1
	moveq #0,d2
	movw d0,d2
	lsrw #5,d2
	andw #0x1fc,d2
	movw 2(a3,d2),d0
	movw d0,2(a3,d1)
	lea 1050(a4),a1
	moveq #0,d3
	movw 0(a1,d2),d3
	movw d3,0(a1,d1)
	addw d3,d3
	addw d3,d3
	lsrw #2,d1
	bchg #0,899(a4)
	jeq Lum_cb
Lum_cw:
	lea 914(a4),a0
	movw d1,0(a0,d3)
	.word 0x13c,0x52
	jne Lum_tw
Lum_yw:
	movw 2(a2),d3
	movw d3,2(a3,d2)
	.word 0x73c,0x12
	jne Lum_vw
Lum_ww:
	addw d3,d3
	addw d3,d3
	lea 1610(a4),a0
	addqw #1,0(a0,d3)
	moveq #0,d0
	movw 1046(a4),d0
	addqw #1,1046(a4)
	moveq #0,d1
	movw 6(a2),d1
	movw d1,0(a1,d2)
	lsrw #2,d2
	lea 978(a4),a0
	cmpw d1,d0
	jeq Lum_ew
	addw d1,d1
	addw d1,d1
	moveq #0,d3
	movw 0(a0,d1),d3
	movw d2,0(a0,d1)
	movw d3,d2
	addw d3,d3
	addw d3,d3
	movw d0,0(a1,d3)
Lum_ew:
	addw d0,d0
	addw d0,d0
	movw d2,0(a0,d0)
	movl 36(a2),1588(a4)
	addqw #8,a2
	lea 1560(a4),a0
	movl (a2)+,(a0)+
	movl (a2)+,(a0)+
	movl (a2)+,(a0)+
	movl (a2)+,(a0)+
	movl (a2)+,(a0)+
	rts
Lum_tw:
	btst #2,d0
	jne Lum_twr
	movl 40(a2),1592(a4)
	movl 44(a2),1596(a4)
	jra Lum_yw
Lum_twr:
	btst #1,d0
	jne Lum_twk
	movl 48(a2),1600(a4)
	jra Lum_yw
Lum_twk:
	movw d1,906(a4)
	jra Lum_yw
Lum_vw:
	btst #2,d3
	jne Lum_vrw
	movl 40(a2),1592(a4)
	movl 44(a2),1596(a4)
	jra Lum_ww
Lum_vrw:
	movl 52(a2),1604(a4)
	jra Lum_ww
Lum_cb:
	subqw #1,902(a4)
	lea 978(a4),a0
	movw d1,0(a0,d3)
	.word 0x13c,0x52
	jne Lum_tb
Lum_yb:
	movw 2(a2),d3
	movw d3,2(a3,d2)
	.word 0x73c,0x12
	jne Lum_vb
Lum_wb:
	addw d3,d3
	addw d3,d3
	lea 1610(a4),a0
	addqw #1,0(a0,d3)
	moveq #0,d0
	movw 1042(a4),d0
	addqw #1,1042(a4)
	moveq #0,d1
	movw 6(a2),d1
	movw d1,0(a1,d2)
	lsrw #2,d2
	lea 914(a4),a0
	cmpw d1,d0
	jeq Lum_eb
	addw d1,d1
	addw d1,d1
	moveq #0,d3
	movw 0(a0,d1),d3
	movw d2,0(a0,d1)
	movw d3,d2
	addw d3,d3
	addw d3,d3
	movw d0,0(a1,d3)
Lum_eb:
	addw d0,d0
	addw d0,d0
	movw d2,0(a0,d0)
	movl 36(a2),1588(a4)
	addqw #8,a2
	lea 1560(a4),a0
	movl (a2)+,(a0)+
	movl (a2)+,(a0)+
	movl (a2)+,(a0)+
	movl (a2)+,(a0)+
	movl (a2)+,(a0)+
	rts
Lum_tb:
	btst #2,d0
	jne Lum_tbr
	movl 40(a2),1592(a4)
	movl 44(a2),1596(a4)
	jra Lum_yb
Lum_tbr:
	btst #1,d0
	jne Lum_tbk
	movl 52(a2),1604(a4)
	jra Lum_yb
Lum_tbk:
	movw d1,910(a4)
	jra Lum_yb
Lum_vb:
	btst #2,d3
	jne Lum_vrb
	movl 40(a2),1592(a4)
	movl 44(a2),1596(a4)
	jra Lum_wb
Lum_vrb:
	movl 48(a2),1600(a4)
	jra Lum_wb
