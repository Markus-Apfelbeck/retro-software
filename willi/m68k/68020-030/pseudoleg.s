| 68020-030 forms (m68k/gen/to68030.py): 0 LEA for ADDA.W #, 0 TST for CMP #0, 0 MOVEQ for a long immediate
| Written by m68k/gen/native000.py (gen_asm68k.py); do not edit.
| pseudo_legal_68k(b, ci, m): movegen.c pseudo_legal_c(), the same answer for every board and any 32 bits as a move.
| Castling, en passant, promotions, double steps and numbers that are no move go to the C, as the call came.
| a0 the board, a1 the low word of the cell of from, d0 eight times the side, d1 four times from, d2 four times to,
| then to - from, d3 the kind of the piece
	.text
	.align 1
	.globl _pseudo_legal_68k
_pseudo_legal_68k:
	movel sp@(12),d0
	movel d0,d1
	andl #0xfffdc408,d1
	jne _pseudo_legal_c
	movel sp@(4),a0
	movel d2,sp@-
	movel d3,sp@-
	lea a0@(194),a1
	moveq #0x77,d1
	andw d0,d1
	addw d1,d1
	addw d1,d1
	moveq #0,d2
	movew d0,d2
	lsrw #5,d2
	andw #0x1dc,d2
	btst #17,d0
	jeq Lpl_quiet
	movew a1@(0,d2:w),d3
	jeq Lpl_no
	lsrw #3,d3
	cmpb a0@(899),d3
	jne Lpl_piece
Lpl_no:
	moveq #0,d0
	movel sp@+,d3
	movel sp@+,d2
	rts
Lpl_quiet:
	tstw a1@(0,d2:w)
	jne Lpl_no
Lpl_piece:
	lea a1@(0,d1:w),a1
	movew a0@(898),d0
	lslw #3,d0
	movew a1@,d3
	eorw d0,d3
	subw d1,d2
	subqw #1,d3
	jmi Lpl_no
	jeq Lpl_pawn
	subqw #1,d3
	jeq Lpl_knight
	subqw #4,d3
	jgt Lpl_no
	jeq Lpl_king
| a line: d3 -3 a bishop, -2 a rook, -1 a queen; a0 the cell of to
	lea a1@(0,d2:w),a0
	asrw #2,d2
	movel a0,d0
	lea _dir_between+119,a0
	moveb a0@(0,d2:w),d1
	jeq Lpl_no
	extw d1
	addqw #1,d3
	jeq Lpl_walk
	lea Lpl_dirs+17,a0
	cmpb a0@(0,d1:w),d3
	jne Lpl_no
Lpl_walk:
	addw d1,d1
	addw d1,d1
Lpl_step:
	addw d1,a1
	cmpl a1,d0
	jeq Lpl_yes
	tstw a1@
	jeq Lpl_step
	jra Lpl_no
Lpl_king:
	tstw d2
	jpl Lpl_k
	negw d2
Lpl_k:
	subqw #4,d2
	jeq Lpl_yes
	subw #56,d2
	jeq Lpl_yes
	subqw #4,d2
	jeq Lpl_yes
	subqw #4,d2
	jeq Lpl_yes
	jra Lpl_no
Lpl_knight:
	tstw d2
	jpl Lpl_n
	negw d2
Lpl_n:
	subw #56,d2
	jeq Lpl_yes
	subw #16,d2
	jeq Lpl_yes
	subw #52,d2
	jeq Lpl_yes
	subqw #8,d2
	jne Lpl_no
Lpl_yes:
	moveq #1,d0
	movel sp@+,d3
	movel sp@+,d2
	rts
| a pawn: d1 four times to, so that a step to the last rank, which must promote, is refused
Lpl_pawn:
	movew a1@(0,d2:w),d3
	addw d2,d1
	tstw d0
	jeq Lpl_white
	negw d2
	cmpw #32,d1
	jlt Lpl_no
	jra Lpl_p
Lpl_white:
	cmpw #448,d1
	jge Lpl_no
Lpl_p:
	tstw d3
	jne Lpl_take
	cmpw #64,d2
	jeq Lpl_yes
	jra Lpl_no
Lpl_take:
	cmpw #60,d2
	jeq Lpl_yes
	cmpw #68,d2
	jeq Lpl_yes
	jra Lpl_no
Lpl_dirs:
	.byte 254,255,254,0,0,0,0,0,0,0,0,0,0,0,0,0,255,0
	.byte 255,0,0,0,0,0,0,0,0,0,0,0,0,0,254,255,254,0
