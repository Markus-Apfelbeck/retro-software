;==============================================================================
; tables.asm - the engine's constant tables and the small code that fills
; their alignment pads
;
; Sources. The move directions, the piece codes and the start position are
; MicroChess's (Peter Jennings, 1976) as CalcSim Chess Poly-88 uses them; the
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


; ---- FEN check: a right needs its king and rook at home: right, square, piece ----
CRCHK:  DB 1, 07h, 06h,  1, 04h, 03h,  2, 00h, 06h,  2, 04h, 03h
        DB 4, 77h, 0Eh,  4, 74h, 0Bh,  8, 70h, 0Eh,  8, 74h, 0Bh, 0

; ---- start position: piece, square (white; black is mirrored as slot + 16) ----
SETUP:  DB 3, 04h,  7, 03h,  6, 00h,  6, 07h,  5, 02h,  5, 05h,  2, 01h,  2, 06h
        DB 1, 10h,  1, 11h,  1, 12h,  1, 13h,  1, 14h,  1, 15h,  1, 16h,  1, 17h

; ---- FRFP: the reverse futility margin by DEPTH, 100 centipawns a ply (CalcSim Chess C64's RFPM 100, to depth 3) ----
        IF !FEV1
RFPMT:  DW 0, 100, 200, 300
        ENDIF
; ---- FQS (QSPRN): per piece type (-, P, N, K, -, B, R, Q) ----
; VQT: the delta test's victim value + the margin 200, in centipawns (the material values VALx of the build's
; tables; the king and the empty types give the margin alone). QRK: a rank with the same order as those values
; (K < P < N < B < R < Q, no ties in any of the three sets) for the defended-victim test, as CalcSim Chess C64 compares
; its value words.
        IF (N48M && ($ >> 8) != (($ + 31) >> 8)) || (!N48M && (NZONES = 1 || ($ >> 8) != (($ + 23) >> 8)))
        ALIGN 32                        ; VQT, QRK and SEEVAL in one page (on the 48K with mirrored sums, and with two zones, without the pad where it fits)
        ENDIF
        ASSERT  ($ >> 8) == (($ + 23) >> 8)
VQT:    DW QDELTA, VALP + QDELTA, VALN + QDELTA, QDELTA, QDELTA, VALB + QDELTA, VALR + QDELTA, VALQ + QDELTA
QRK:    DB 0, 2, 3, 1, 0, 4, 5, 6
        IF FSEE
; SEEVAL: SEE's exchange values by piece type (0 -, 1 P, 2 N, 3 K: 40, more than any material swing,
; 4 -, 5 B, 6 R, 7 Q), in pawns so the gain list fits signed bytes (in the pad before PSTIX's ALIGN 32).
; CalcSim Chess C64's values, so the two engines prune the same captures. Since 2026.2 only the
; source of INIT1's copy to SEEVS (vars.asm); SEE reads the copy.
SEEVAL: DB      0, 1, 3, 40, 0, 3, 5, 9
        ASSERT  (SEEVAL >> 8) == ((SEEVAL + 7) >> 8)
        ENDIF
PST2H   EQU PSTRD3 >> 8                 ; (FTP) the end-game set's page (as VTINIT reads it: vars.asm PSTRD3)

; ---- piece-square tables, 0x88 layout: each 16-byte row holds two tables ----
; page PSTH:   pawn (00h + sq), knight (08h + sq), bishop (80h + sq), rook (88h + sq)
; page KPSTH:  queen (00h + sq), king middle game (08h + sq), king end game (80h + sq)
; Black's pieces read the square mirrored (sq XOR 70h).
; The pages themselves are data in ZB2's piece-free pages, assembled after CODEEND (core.asm): PSTDAT
; (page PSTH) at PSTPG1, KPST (page KPSTH) at PSTPG2, with FTP the end-game set's PST2 at PSTPG3.
PSTH    EQU PSTRD1 >> 8                 ; (= PSTDAT's page as VTINIT reads it; KPST's: KPSTH)
KPSTH   EQU PSTPG2 >> 8

; ---- generator entry per piece type 0-7 (types 0, 4: no piece), in one page. GEN adds the table's low byte.
; Until 11 Dec 2026 GEN indexed it as page-aligned, which it was only by accident; when LMRT left the program
; GTAB moved to 2DD0h and perft hung at depth 1. The ASSERT now states the real requirement. ----
        IF (N48M && ($ & 0FFh) > 0F0h) || (!N48M && NZONES = 1)      ; on the 48K with mirrored sums only where the table would cross a page
        ALIGN 16
        ENDIF
        IF FTTOB
; (FTTOB) Type 0 is reached after all. TTCLR clears the depth bytes only, so in RAM that was not zero a table slot never
; written can match by its leftover check bytes, and its leftover 'from' can be off the board. There BRD's sentinel 80h
; passes TTSTAGE's test for a white piece, and SLT's byte, which is not a slot (INIT1 keeps SEE's values at 08h-0Fh), leads
; GENONE to a captured piece or none: JP (HL) to 0000h. With a RET here the list stays empty and TTSTAGE drops the hint.
; No byte and no T-state more on any path that worked before. A test of the from-square in TTSTAGE costs 4 T a node.
GTAB:   DW GNONE, GPAWN, GKNI, GKING, GNONE, GBIS, GROOK, GQUEEN
        ELSE
GTAB:   DW 0, GPAWN, GKNI, GKING, 0, GBIS, GROOK, GQUEEN
        ENDIF
        ASSERT  (GTAB & 0FFh) <= 0F0h
        IF FGENQ
; GENQ's handler per piece type 0-7, in one page (GQPIECE adds 2 x type to its low byte); ROOKD: the
; rook's directions as a 0-terminated list (GQRAYS walks DIRS, DIRS + 4 or ROOKD to the 0)
GQT:    DW 0, GQPAWN, GQKNI, GQKING, 0, GQBIS, GQROOK, GQQUEEN
        ASSERT  (GQT >> 8) == ((GQT + 15) >> 8)
ROOKD:  DB 01h, 0FFh, 10h, 0F0h, 0
        ENDIF
        IF FHIST
; ---- FHIST: the history row of each piece code: bits, page (vars.asm HIST); codes 0, 4, 8, 12 have none
; (their entries name code 1's row: HCUR's start value, read only before a full generation, which never comes
; after INITT in a search). HCT and SQT first sat in GCT's ALIGN gap (genc.asm) for code room, HCT later with an ALIGN 32;
; GENQ's arrival moved both here (the gap holds GENQ) and checks their pages by ASSERT only, which
; saves the pad. ----
        IF !(((($ + 31) >> 8) == ($ >> 8)) && ((($ + 40) >> 8) == (($ + 32) >> 8)))
        ALIGN   256                     ; (only where HCT or SQT would cross a page; no build of a release pads here)
        ENDIF
        IF FKEY1
KRT:                                    ; FKEY1: a piece code's row in KT, as HCT's: bits of L, page
        MACRO   KRW row, page
        DB      row, HIGH KT + page
        ENDM
        DB      0, 0                    ; 0 (none)
        KRW     00h, 0                  ; 1 P
        KRW     08h, 0                  ; 2 N
        KRW     80h, 0                  ; 3 K
        DB      0, 0
        KRW     88h, 0                  ; 5 B
        KRW     00h, 1                  ; 6 R
        KRW     08h, 1                  ; 7 Q
        DB      0, 0
        KRW     80h, 1                  ; 9 p
        KRW     88h, 1                  ; 10 n
        KRW     00h, 2                  ; 11 k
        DB      0, 0
        KRW     08h, 2                  ; 13 b
        KRW     80h, 2                  ; 14 r
        KRW     88h, 2                  ; 15 q
        ASSERT  HIGH KRT == HIGH ($ - 1)
        ENDIF
HCT:    DB 08h, HISTP0, 08h, HISTP0, 80h, HISTP0, 88h, HISTP0      ; 0 (none), 1 P, 2 N, 3 K
        DB 08h, HISTP0, 08h, HISTP1, 80h, HISTP1, 88h, HISTP1      ; 4 (none), 5 B, 6 R, 7 Q
        DB 08h, HISTP0, 00h, HISTP0, 00h, HISTP1, 80h, HISTP2      ; 8 (none), 9 p, 10 n, 11 k
        DB 08h, HISTP0, 88h, HISTP2, 80h, HISTP3, 88h, HISTP3      ; 12 (none), 13 b, 14 r, 15 q
; SQT: the history bonus by DEPTH, depth squared capped at 54 (the 6510's SQTAB; index min(DEPTH, 8))
SQT:    DB 0, 1, 4, 9, 16, 25, 36, 49, 54
        ASSERT  ((HCT + 31) >> 8) == (HCT >> 8) && ((SQT + 8) >> 8) == (SQT >> 8)   ; (one page each: INC L)
        ENDIF
