; CHESS8080-2026 - CHESS51, completed edition 2026-12-01: move
; search finished and modern search added (alpha-beta, move
; ordering, ...). Original 1970s port kept unchanged alongside.
; Copyright 1976 Peter Jennings benlo.com
; MIT License (MicroChess derivation; 2026 additions too):
; Permission is hereby granted, free of charge, to any person
; obtaining a copy of this software and associated
; documentation files (the "Software"), to deal in the
; Software without restriction, including without limitation
; the rights to use, copy, modify, merge, publish, distribute,
; sublicense, and/or sell copies of the Software, and to
; permit persons to whom the Software is furnished to do so,
; subject to the following conditions:
; The above copyright notice and this permission notice shall
; be included in all copies or substantial portions of the
; Software.
; THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY
; KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE
; WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR
; PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR
; COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
; LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR
; OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE
; SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.
;
;** CHESS **  VER 0.51  02/24/79
;
; The 1979 tape holds an unfinished 8080
; port of MicroChess (1977): title, command loop, board
; display and move entry are there; the move generator and
; the search (GO, H047D) are not. This edition completes it.
; Every routine is listed in CHANGES.TXT: KEPT (as in 1979),
; CHANGED (1979 routine, new insides) or NEW (2026).
;
; 2026 enhancements (marked ";2026" below):
;  - legal chess: castling, en passant, all promotions,
;    check, checkmate, stalemate, 50-move rule, repetition
;  - alpha-beta search (negamax) with iterative deepening,
;    a time limit per move (S/B/N = 5/15/45 seconds),
;    quiescence search of captures, check extension
;  - futility pruning of quiet moves one ply from the leaves
;  - move ordering: best move of the last iteration first,
;    captures by MVV-LVA, two killer moves per ply
;  - evaluation: material plus piece-square tables
;  - a small opening book (main lines, both colours)
;  - commands B (take back), F (set up FEN), P (perft),
;    H (help); algebraic entry (e2e4) besides 64-44
;
; Sources: MicroChess by P. Jennings (1976), the published
; algorithm and Apple I source listing (piece tables, the
; MOVEX directions, the S/B/N modes); piece-square values
; from T. Michniewski, Simplified Evaluation Function
; (chessprogramming wiki). The code is new 8080 code.
;
; Memory: program 2000H-3FFFH (tape), work area 4000H-5FFFH.
; Runs on a 16K, 32K or 48K Poly-88. Start: 2000H.
;
CROUT	EQU	038DH		;monitor: new line (1979)
TIMER	EQU	0C00H		;monitor: 60 Hz tick count
;
; work area (not on tape), 2026
RAM	EQU	4000H
BRD	EQU	RAM		;board: [sq] piece, [sq+8] slot
BRDH	EQU	40H
DIRT	EQU	RAM+100H	;line direction of a difference
DIRTH	EQU	41H
PLIST	EQU	RAM+200H	;32 slots: square or 0CCH
PLISTH	EQU	42H
STM	EQU	RAM+220H	;side to move: 0 white, 8 black
CASTL	EQU	RAM+221H	;1 W O-O 2 W O-O-O 4 B O-O 8 B O-O-O
EPSQ	EQU	RAM+222H	;en passant square or 0CCH
HMC	EQU	RAM+223H	;half moves since capture/pawn
SCORE	EQU	RAM+224H	;material+tables, white's view
POSLEN	EQU	38		;PLIST..SCORE+1
SNAP	EQU	RAM+300H	;start position: board + block
VARS	EQU	RAM+440H
GFROM	EQU	VARS		;generator: from square
GCODE	EQU	VARS+1		;generator: piece
CAPONL	EQU	VARS+2		;1: captures and queening only
MVPUT	EQU	VARS+3		;next free move entry
UNDOP	EQU	VARS+5		;next free undo record
KIL1	EQU	VARS+7		;killers of this ply (from,to)
KIL2	EQU	VARS+9
ATBY	EQU	VARS+11		;attacking colour
AKCNT	EQU	VARS+12
AKDIR	EQU	VARS+13
ALPHA	EQU	VARS+14		;search window (biased)
BETA	EQU	VARS+16
DEPTH	EQU	VARS+18		;remaining depth
LEGAL	EQU	VARS+19		;legal moves tried (with DEPTH)
INCHK	EQU	VARS+20		;1 in check, +80H rest unsorted
PLY	EQU	VARS+21		;(with INCHK)
MVCUR	EQU	VARS+22		;current move entry
MVHI	EQU	VARS+24		;end of this node's moves
NODES	EQU	VARS+26		;4 bytes
TSTART	EQU	VARS+30
TLIMIT	EQU	VARS+32
ABORT	EQU	VARS+34
ENDG	EQU	VARS+35		;king table: 08H middle 80H end
MFROM	EQU	VARS+36		;MAKE: from (8 bytes saved)
MTO	EQU	VARS+37
MFLAG	EQU	VARS+38
MPC	EQU	VARS+39		;moving piece
MSLOT	EQU	VARS+40
MCAP	EQU	VARS+41		;captured piece or 0
MCSL	EQU	VARS+42
MCSQ	EQU	VARS+43
MTMP	EQU	VARS+44
PKBEST	EQU	VARS+45
GCRT	EQU	VARS+47
GCBS	EQU	VARS+48
RMLO	EQU	VARS+49		;root moves
RMHI	EQU	VARS+51
RIDX	EQU	VARS+53
RBI	EQU	VARS+55
RALPHA	EQU	VARS+57
CDEP	EQU	VARS+59
RBEST	EQU	VARS+60		;chosen move (from,to,flag)
RSC	EQU	VARS+64		;its score
RDEP	EQU	VARS+66		;depth completed (0 book)
RKIND	EQU	VARS+67		;0 search 1 book 2 only move
HUMAN	EQU	VARS+68		;human's colour (board view)
AUTO	EQU	VARS+69		;show board after moves
MODE	EQU	VARS+70		;ticks per move (2)
NPLY	EQU	VARS+72		;moves in GAME (2)
BOOKOK	EQU	VARS+74		;game began at the start
PCNT	EQU	VARS+75		;perft count (4)
INP	EQU	VARS+79		;parser pointer (2)
PFROM	EQU	VARS+81
PTO	EQU	VARS+82
PPRO	EQU	VARS+83
PSUF	EQU	VARS+84
XMASK	EQU	VARS+85		;display <-> board squares
TMPW	EQU	VARS+86		;2
DIGF	EQU	VARS+88
NCAND	EQU	VARS+89
CAND	EQU	VARS+90		;16 book candidates (2 each)
RAWIN	EQU	VARS+122
RLAST	EQU	VARS+123	;1: last iteration not complete
SPSAV	EQU	VARS+124	;2
FUTV	EQU	VARS+126	;futility bound (2)
FUTON	EQU	VARS+128
RTIME	EQU	VARS+129	;think time in ticks (2)
INBUF	EQU	RAM+500H	;input line (1979: H0D0A)
KILLS	EQU	RAM+580H	;killers, 4 bytes a ply
GAME	EQU	RAM+680H	;moves played: from,to,flag
GKEYS	EQU	RAM+0B40H	;position keys of the game (2)
UNDO	EQU	RAM+0E00H	;undo records, 16 bytes each
MVSTK	EQU	RAM+1100H	;move entries: from,to,flag,score
MVLIM	EQU	RAM+1B00H	;no new node above this
STKTOP	EQU	RAM+2000H	;stack, down to RAM+1C00H
MAXPLY	EQU	40
MAXNP	EQU	400		;game length limit (plies)
LOWB	EQU	0AD0H		;-30000 biased
HIGHB	EQU	0F530H		;+30000 biased
MATEL	EQU	64A8H		;mated (-7000 biased) + ply
;
; squares (rank 1 = 0, file a = 0), for the opening book
A1	EQU	00H
B1	EQU	01H
C1	EQU	02H
D1	EQU	03H
E1	EQU	04H
F1	EQU	05H
G1	EQU	06H
H1	EQU	07H
A2	EQU	10H
B2	EQU	11H
C2	EQU	12H
D2	EQU	13H
E2	EQU	14H
F2	EQU	15H
G2	EQU	16H
H2	EQU	17H
A3	EQU	20H
B3	EQU	21H
C3	EQU	22H
D3	EQU	23H
E3	EQU	24H
F3	EQU	25H
G3	EQU	26H
H3	EQU	27H
A4	EQU	30H
B4	EQU	31H
C4	EQU	32H
D4	EQU	33H
E4	EQU	34H
F4	EQU	35H
G4	EQU	36H
H4	EQU	37H
A5	EQU	40H
B5	EQU	41H
C5	EQU	42H
D5	EQU	43H
E5	EQU	44H
F5	EQU	45H
G5	EQU	46H
H5	EQU	47H
A6	EQU	50H
B6	EQU	51H
C6	EQU	52H
D6	EQU	53H
E6	EQU	54H
F6	EQU	55H
G6	EQU	56H
H6	EQU	57H
A7	EQU	60H
B7	EQU	61H
C7	EQU	62H
D7	EQU	63H
E7	EQU	64H
F7	EQU	65H
G7	EQU	66H
H7	EQU	67H
A8	EQU	70H
B8	EQU	71H
C8	EQU	72H
D8	EQU	73H
E8	EQU	74H
F8	EQU	75H
G8	EQU	76H
H8	EQU	77H
;
	ORG	2000H
	JMP	START
;
; small tables (2026); kept inside page 20H
DIRS	DB	01H,0FFH,10H,0F0H	;rook (MOVEX, 1977)
	DB	11H,0FH,0EFH,0F1H	;bishop
	DB	0
KNOFF	DB	21H,1FH,12H,0EH,0F2H,0EEH,0E1H,0DFH,0
; per piece type: table offset, page, material (2)
PSTIX	DB	0,0,0,0			;-
	DB	0,21H,100,0		;1 P   100
	DB	8,21H,40H,1		;2 N   320
	DB	8,22H,0,0		;3 K (EVAL)
	DB	0,0,0,0			;-
	DB	80H,21H,4AH,1		;5 B   330
	DB	88H,21H,0F4H,1		;6 R   500
	DB	0,22H,84H,3		;7 Q   900
GTAB	DW	GPAWN,GKNI,GKING,0,GBIS,GROOK,GQUEEN
PLET	DB	' PNK BRQ'		;letters by type
; castling rights lost when a move touches a square
CRTAB	DB	A1,0FDH,E1,0FCH,H1,0FEH
	DB	A8,0F7H,E8,0F3H,H8,0FBH,0FFH
; start position: piece, square (white; black mirrored)
SETUP	DB	3,E1,7,D1,6,A1,6,H1,5,C1,5,F1,2,B1,2,G1
	DB	1,A2,1,B2,1,C2,1,D2,1,E2,1,F2,1,G2,1,H2
;
; piece-square tables (Michniewski), 0x88 layout
	ORG	2100H
PST	DS	0
;@PST
;
	ORG	2300H
