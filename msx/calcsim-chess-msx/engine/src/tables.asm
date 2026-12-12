;==============================================================================
; tables.asm - the engine's constant tables and the small code that fills
; their alignment pads
;
; Sources. The move directions, the piece codes and the start position are
; MicroChess's (Peter Jennings, 1976) as CHESS8080-2026 uses them; the
; integers must be the same, because node identity with that engine was the
; first test this one passed (10 Dec 2026). The piece-square values come from
; the set chosen by TUNED (pst-t0/t4/t11.asm), all in the 0x88 layout.
;
; Piece codes: bit 3 colour (0 white, 8 black); type 1 pawn, 2 knight, 3 king,
; 5 bishop, 6 rook, 7 queen. Types 0 and 4 are unused, so bit 2 marks a slider
; (5, 6, 7) and the bits of 5 and 6 combine to 7: the queen is bishop OR rook.
; The unused codes 0, 4, 8 and 12 leave their value pages free, and the
; engine puts other tables there (vars.asm).
;
; Alignment. Several tables are read with only L computed (H fixed), so they
; must not cross a 256-byte page; the ALIGN directives and ASSERTs guard that.
; The pads they leave are not wasted: SEEV and SEEVAL sit in two of them.
;==============================================================================

; ---- move directions: orthogonal (4), diagonal (4); the king uses all 8 ----
DIRS:   DB 01h, 0FFh, 10h, 0F0h
        DB 11h, 0Fh, 0EFh, 0F1h
        DB 0
KNOFF:  DB 21h, 1Fh, 12h, 0Eh, 0F2h, 0EEh, 0E1h, 0DFh, 0


; ---- the bit of each piece code in the CHKQ attack table (ATKINI) ----
PBITS:  DB 0, 01h, 02h, 04h, 0, 10h, 20h, 40h           ; -, P, N, K, -, B, R, Q
        DB 0, 08h, 02h, 04h, 0, 10h, 20h, 40h           ;    black (pawn 08h)

; ---- castling rights lost when a move touches a square: square, AND mask ----
CRTAB:  DB 00h, 0FDh, 04h, 0FCh, 07h, 0FEh      ; a1, e1, h1
        DB 70h, 0F7h, 74h, 0F3h, 77h, 0FBh      ; a8, e8, h8
        DB 0FFh

; ---- FEN check: a right needs its king and rook at home: right, square, piece ----
CRCHK:  DB 1, 07h, 06h,  1, 04h, 03h,  2, 00h, 06h,  2, 04h, 03h
        DB 4, 77h, 0Eh,  4, 74h, 0Bh,  8, 70h, 0Eh,  8, 74h, 0Bh, 0

; ---- start position: piece, square (white; black is mirrored as slot + 16) ----
SETUP:  DB 3, 04h,  7, 03h,  6, 00h,  6, 07h,  5, 02h,  5, 05h,  2, 01h,  2, 06h
        DB 1, 10h,  1, 11h,  1, 12h,  1, 13h,  1, 14h,  1, 15h,  1, 16h,  1, 17h

; ---- FRFP: the reverse futility margin by DEPTH, 100 centipawns a ply (CHESS64's RFPM 100, to depth 3) ----
RFPMT:  DW 0, 100, 200, 300
        IF FSEE
;------------------------------------------------------------------------------
; SEEV - SEE's value of a piece, in pawn units
;   In:  A = piece code.  Out: A = SEEVAL[A AND 7].  Clobbers: F, HL.
;   Cycles: 48 T on the MSX's Z80 with the RET (M1 waits included), 18 more
;   for the CALL. On the depth-4 profile (12 Dec 2026, 37 positions, 111,630
;   nodes) SEEV costs 263 T-states per search node on the Z80 and 108 cycles
;   on the R800, about half of it CALL and RET.
; It sits in the pad before VQT's ALIGN 32, which is why it is a subroutine at
; all: the code area had no room left for inline copies.
;------------------------------------------------------------------------------
SEEV:   and     7
        add     a,SEEVAL & 0FFh
        ld      l,a
        ld      h,SEEVAL >> 8
        ld      a,(hl)
        ret
        ENDIF
; ---- FQS (QSPRN): per piece type (-, P, N, K, -, B, R, Q) ----
; VQT: the delta test's victim value + the margin 200, in centipawns (the material values VALx of the build's
; tables; the king and the empty types give the margin alone). QRK: a rank with the same order as those values
; (K < P < N < B < R < Q, no ties in any of the three sets) for the defended-victim test, as CHESS64 compares
; its value words.
        ALIGN 32                        ; (VQT and QRK in one page)
VQT:    DW 200, VALP + 200, VALN + 200, 200, 200, VALB + 200, VALR + 200, VALQ + 200
QRK:    DB 0, 2, 3, 1, 0, 4, 5, 6
        IF FSEE
; SEEVAL: SEE's exchange values by piece type (0 -, 1 P, 2 N, 3 K: 40, more than any material swing,
; 4 -, 5 B, 6 R, 7 Q), in pawns so the gain list fits signed bytes (in the pad before PSTIX's ALIGN 32).
; CHESS64's values, so the two engines prune the same captures.
SEEVAL: DB      0, 1, 3, 40, 0, 3, 5, 9
        ASSERT  (SEEVAL >> 8) == ((SEEVAL + 7) >> 8)
        ENDIF
; ---- PSTIX: per piece type, VTINIT's recipe for the value pages: the column offset of the type's table
; in its PST page, that page, and the type's material value (2 bytes) ----
        ALIGN 32
PSTIX:  DB 0, 0, 0, 0                           ; -
        DB 00h, PSTH, LOW VALP, HIGH VALP       ; 1 pawn
        DB 08h, PSTH, LOW VALN, HIGH VALN       ; 2 knight
        DB 08h, KPSTH, 0, 0                     ; 3 king (EVAL adds it)
        DB 0, 0, 0, 0                           ; -
        DB 80h, PSTH, LOW VALB, HIGH VALB       ; 5 bishop
        DB 88h, PSTH, LOW VALR, HIGH VALR       ; 6 rook
        DB 00h, KPSTH, LOW VALQ, HIGH VALQ      ; 7 queen
        IF FTP
; FTP: the end-game set's index, as the 6510's PSTIX2: the pages of PST2 and KPST's upper half (tools/
; pstgen.py repacks it: king end game at 80h + sq, queen end game at 88h + sq), the values VALxE (the pawn's
; VALP shared); the king 0 (EVAL adds its end-game table)
        ALIGN 32
PSTIX2: DB 0, 0, 0, 0                           ; -
        DB 00h, PST2H, LOW VALP, HIGH VALP      ; 1 pawn
        DB 08h, PST2H, LOW VALNE, HIGH VALNE    ; 2 knight
        DB 80h, KPSTH, 0, 0                     ; 3 king (EVAL adds it)
        DB 0, 0, 0, 0                           ; -
        DB 80h, PST2H, LOW VALBE, HIGH VALBE    ; 5 bishop
        DB 88h, PST2H, LOW VALRE, HIGH VALRE    ; 6 rook
        DB 88h, KPSTH, LOW VALQE, HIGH VALQE    ; 7 queen
PST2H   EQU PSTPG3 >> 8
; PHWT: the phase weight by type (N, B 1, R 2, Q 4; pawn, king 0), the 6510's PHW; VTINIT copies it to PHW
PHWT:   DB 0, 0, 1, 0, 0, 1, 2, 4
        ENDIF

; ---- piece-square tables, 0x88 layout: each 16-byte row holds two tables ----
; page PSTH:   pawn (00h + sq), knight (08h + sq), bishop (80h + sq), rook (88h + sq)
; page KPSTH:  queen (00h + sq), king middle game (08h + sq), king end game (80h + sq)
; Black's pieces read the square mirrored (sq XOR 70h).
; The pages themselves are data in ZB2's piece-free pages, assembled after CODEEND (core.asm): PSTDAT
; (page PSTH) at PSTPG1, KPST (page KPSTH) at PSTPG2, with FTP the end-game set's PST2 at PSTPG3.
PSTH    EQU PSTPG1 >> 8                 ; (= PSTDAT's page; KPST's: KPSTH)
KPSTH   EQU PSTPG2 >> 8

        IF FLMR
;------------------------------------------------------------------------------
; LMRINI - build the late-move reduction table LMRT
;
; LMRT[d][m] = floor(0.75 + ln d x ln m / 2.5), CHESS64's table, in the form
; popularised by Stockfish's logarithmic reductions [1]: d = min(DEPTH, 7) the
; row, m = min(the move's number among the legal ones, 31) the column. Each row
; is a step function of m with values 0-3, so 24 bytes of thresholds (LMRTT:
; per row the first m with a value of at least 1, 2 and 3; 32 = never) rebuild
; the 256-byte table. On 11 Dec 2026 the code had reached 2DC8h with the
; table's ALIGN 256 next; building it at ENG_INIT into 7F00h-7FFFh (engine RAM
; above the stack, unused until then) freed 256 bytes plus the pad. Every
; entry was checked equal to the former table.
;
;   In:       nothing.  Out: LMRT filled.
;   Clobbers: AF, BC, DE, HL.
;   Cycles:   runs once per ENG_INIT (cold).
;
; [1] Chess Programming Wiki, "Late Move Reductions",
;     https://www.chessprogramming.org/Late_Move_Reductions
;------------------------------------------------------------------------------
LMRTT:  DB 32, 32, 32,  32, 32, 32,  3, 32, 32,  2, 18, 32,  2, 10, 32,  2, 7, 32,  2, 6, 24,  2, 5, 19
LMRINI: ld      hl,LMRT
        ld      de,LMRTT
.row:   ld      c,0                     ; C = m
.col:   ld      b,0                     ; B = the value: how many thresholds m reaches
        ex      de,hl
        ld      a,c
        cp      (hl)
        jr      c,.n1
        inc     b
.n1:    inc     hl
        cp      (hl)
        jr      c,.n2
        inc     b
.n2:    inc     hl
        cp      (hl)
        jr      c,.n3
        inc     b
.n3:    dec     hl
        dec     hl
        ex      de,hl
        ld      (hl),b
        inc     l
        inc     c
        ld      a,c
        cp      32
        jr      nz,.col
        inc     de                      ; the next row's thresholds
        inc     de
        inc     de
        ld      a,l
        or      a
        jr      nz,.row                 ; 8 rows of 32: L wraps to 0 after the last
        ret
        ENDIF
; ---- generator entry per piece type 0-7 (types 0, 4 unused), in one page. GEN adds the table's low byte.
; Until 11 Dec 2026 GEN indexed it as page-aligned, which it was only by accident; when LMRT left the program
; GTAB moved to 2DD0h and perft hung at depth 1. The ASSERT now states the real requirement. ----
        ALIGN 16
GTAB:   DW 0, GPAWN, GKNI, GKING, 0, GBIS, GROOK, GQUEEN
        ASSERT  (GTAB & 0FFh) <= 0F0h
