;==============================================================================
; rtfill.asm - fills the value pages for the root's pawns and kings (FRTB's overlay)
;
; Assembled on its own against the engine's symbols (tools/rtimage.py), stored behind the
; ten table sets, copied to RTRUN and run there by RTBSET (rtb.asm).
;
; For each side: take the set of the two kings' wings into RTTAB, add the terms, write
; the side's twelve tables (six pieces, middle game and end game) into VT and VT2.
; All squares are the side's own view: rank 0 is its first rank.
;
; RTTAB: piece p (pawn, knight, king, bishop, rook, queen) at 128 p, middle game at +0,
; end game at +64, a byte a square: the value less the piece's base (RBASE), so a piece of
; any table fits a byte. Adding a term is an 8-bit add; the sums wrap nowhere, which
; rtimage.py proves for every square from the terms' largest totals.
;
; A condition is a byte a rank, bit = file, and MASK adds a weight where it holds. What
; depends on the file alone goes into one spare rank first (ROW) and from there to all
; eight. Weights: rtweights.inc, generated with the sets.
;==============================================================================
        DEVICE  NOSLOT64K
        INCLUDE "rtsyms.inc"            ; the engine's addresses
        ORG     RTRUN

OWN     EQU     RTNEW + 48h             ; own pawns by rank; 8 zero bytes on either side
OPP     EQU     RTNEW + 68h             ; the other side's
BELOW   EQU     RTNEW + 88h             ; own pawns on this rank and behind it
ROW     EQU     RTNEW + 0A0h            ; a rank of values, middle game; end game at + 40h

RUN:    xor     a
        call    SIDE
        ld      a,8
SIDE:   ld      (COL),a
        ; the kings, and the set
        ld      hl,RTNEW + 1            ; own and enemy king
        ld      de,RTNEW + 11h
        or      a
        jr      z,.k1
        ex      de,hl
.k1:    ld      a,(de)
        ld      (EKING),a
        ld      a,(RTNEW)
        add     a,a
        ld      a,9                     ; an end game: the plain set
        jr      c,.set
        ld      a,(hl)
        call    WING
        ld      c,a
        add     a,a
        add     a,c
        ld      c,a
        ld      a,(EKING)
        call    WING
        add     a,c
.set:   ld      h,a                     ; RTSRC + 768 a
        add     a,a
        add     a,h
        add     a,RTSRC >> 8
        ld      h,a
        ld      l,0
        ld      de,RTTAB
        ld      b,12
        call    RTCPY
        ld      a,(RTNEW)
        add     a,a
        call    nc,TERMS
        jp      WRITE

WING:   and     7                       ; the file group of square A: a-c 0, d-e 1, f-h 2
        cp      3
        ld      b,0
        jr      c,.w
        inc     b
        cp      5
        jr      c,.w
        inc     b
.w:     ld      a,b
        ret

;------------------------------------------------------------------------------
; TERMS - everything that is not in the sets
;------------------------------------------------------------------------------
TERMS:  ld      hl,OWN - 8              ; the three masks and their margins
        ld      b,100h - ((OWN - 8) & 0FFh) ; (to the page's end: ROW's second half with them)
.z:     ld      (hl),0
        inc     l
        djnz    .z
        ld      hl,RTNEW + 8            ; white pawns by rank
        ld      de,RTNEW + 18h          ; black pawns
        ld      a,(COL)
        or      a
        jr      nz,.black
        ld      bc,OWN
        call    COPY
        ex      de,hl
        ld      bc,OPP
        call    COPY
        jr      .both
.black: ld      bc,OPP + 7
        call    FLIP
        ex      de,hl
        ld      bc,OWN + 7
        call    FLIP
.both:
        ; by files: FOWN, FOPP; BELOW on the way up
        ld      hl,OWN
        ld      de,BELOW
        ld      bc,800h
.f1:    ld      a,(hl)
        or      c
        ld      c,a
        ld      (de),a
        inc     l
        inc     e
        djnz    .f1
        ld      a,c
        ld      (FOWN),a
        ld      hl,OPP
        ld      bc,800h
.f2:    ld      a,(hl)
        or      c
        ld      c,a
        inc     l
        djnz    .f2
        ld      a,c
        ld      (FOPP),a

        ; ---- what a file decides ----
        ; a pawn without own pawns beside its file
        ld      a,(FOWN)
        call    SPREAD
        ld      (SOWN),a
        cpl
        ld      c,a
        ld      de,W_ISOLATED
        ld      hl,ROW
        call    MASK
        ld      hl,RTTAB
        call    COLS
        ; a rook: no pawn, no own pawn, no own pawn next to the enemy king
        ld      a,(FOWN)
        ld      b,a
        ld      a,(FOPP)
        or      b
        cpl
        ld      c,a
        ld      de,W_ROOK_OPEN
        ld      hl,ROW
        call    MASK
        ld      a,(FOPP)
        ld      b,a
        ld      a,(FOWN)
        cpl
        and     b
        ld      c,a
        ld      de,W_ROOK_HALF
        ld      l,ROW & 0FFh
        call    MASK
        ld      a,(EKING)
        and     7
        ld      b,a
        inc     b
        ld      a,80h
.kb:    rlca
        djnz    .kb
        ld      b,a
        call    SPREAD
        or      b
        ld      b,a
        ld      a,(FOWN)
        cpl
        and     b
        ld      c,a
        ld      de,W_ROOK_KFILE
        ld      l,ROW & 0FFh
        call    MASK
        ld      hl,RTTAB + 4 * 128
        call    COLS
        ; a king: each of its three files without an own pawn, without an enemy pawn
        ld      a,(FOWN)
        ld      de,W_KING_OPEN
        call    THREE
        ld      a,(FOPP)
        ld      de,W_KING_EHALF
        call    THREE
        ld      hl,RTTAB + 2 * 128
        call    COLS

        ; ---- bishops: own and enemy pawns on their colour ----
        call    BISHOPS

        ; ---- by ranks, from the far end: AHOWN, AHOPP own and enemy pawns in front, PASS own passed pawns in front ----
        xor     a
        ld      (AHOWN),a
        ld      (AHOPP),a
        ld      (PASS),a
        ld      a,7
.rank:  ld      (RANK),a
        ; pawns
        ld      a,(AHOWN)
        ld      c,a
        ld      de,W_DOUBLED
        call    PAWN
        call    ATRANK                  ; HL = OWN + rank
        ld      a,(hl)
        call    SPREAD
        ld      c,a
        ld      de,W_PHALANX
        call    PAWN
        call    ATRANK
        dec     l
        ld      a,(hl)
        call    SPREAD
        ld      (DEFEND),a              ; what own pawns defend on this rank
        ld      c,a
        ld      de,W_CHAIN
        call    PAWN
        ld      a,(AHOPP)
        ld      b,a
        call    SPREAD
        ld      (SOPP),a                ; the files whose neighbours hold an enemy pawn in front
        or      b
        cpl
        ld      (FREE),a                ; the files where a pawn here is passed
        ld      a,(RANK)
        or      a
        jr      z,.p1
        cp      7
        jr      z,.p1
        add     a,a
        add     a,(W_PASSED - 2) & 0FFh
        ld      l,a
        adc     a,(W_PASSED - 2) >> 8
        sub     l
        ld      h,a
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        ld      a,(FREE)
        ld      c,a
        call    PAWNW
.p1:    ld      a,(RANK)
        cp      6
        jr      nc,.p2
        call    ATRANK
        ld      a,l
        add     a,BELOW - OWN
        ld      l,a
        ld      a,(hl)
        call    SPREAD
        cpl
        ld      b,a                     ; no own pawn beside or behind
        ld      a,(SOWN)
        and     b
        ld      b,a                     ; but one further on
        ld      a,l
        sub     BELOW - OPP - 2
        ld      l,a
        ld      a,(hl)                  ; and the square in front attacked
        call    SPREAD
        and     b
        ld      c,a
        ld      de,W_BACKWARD
        call    PAWN
.p2:    ; knights and bishops a pawn defends; outposts
        ld      a,(DEFEND)
        ld      c,a
        ld      de,W_DEF_N
        ld      a,1
        call    PIECE
        ld      a,(DEFEND)
        ld      c,a
        ld      de,W_DEF_B
        ld      a,3
        call    PIECE
        ld      a,(RANK)
        sub     3
        cp      3
        jr      nc,.p3
        ld      a,(SOPP)
        cpl
        ld      c,a
        ld      a,(DEFEND)
        and     c
        ld      c,a
        push    bc
        ld      de,W_OUT_N
        ld      a,1
        call    PIECE
        pop     bc
        ld      de,W_OUT_B
        ld      a,3
        call    PIECE
.p3:    ; rooks behind an own passed pawn; on the seventh with the king on the eighth
        ld      a,(PASS)
        ld      c,a
        ld      de,W_ROOK_PASSER
        ld      a,4
        call    PIECE
        ld      a,(RANK)
        cp      6
        jr      nz,.p4
        ld      a,(COL)                 ; the enemy king on its first rank: 7 for white's enemy, 0 for black's
        or      a
        ld      a,(EKING)
        jr      nz,.p5
        cpl
.p5:    and     70h
        jr      nz,.p4
        ld      c,0FFh
        ld      de,W_ROOK7
        ld      a,4
        call    PIECE
.p4:    ; this rank joins what lies in front
        call    ATRANK
        ld      a,(FREE)
        and     (hl)
        ld      b,a
        ld      a,(PASS)
        or      b
        ld      (PASS),a
        ld      a,(AHOWN)
        or      (hl)
        ld      (AHOWN),a
        ld      a,l
        add     a,OPP - OWN
        ld      l,a
        ld      a,(AHOPP)
        or      (hl)
        ld      (AHOPP),a
        ld      a,(RANK)
        sub     1
        jp      nc,.rank
        IF RTMOB
        jp      MOBIL
        ELSE
        ret
        ENDIF

ATRANK: ld      a,(RANK)
        add     a,OWN & 0FFh
        ld      l,a
        ld      h,OWN >> 8
        ret

; THREE: a king's files f - 1, f, f + 1 with no pawn in A: the weight at DE for each, into ROW
THREE:  cpl
        ld      b,a
        ld      c,a
        push    bc
        push    de
        call    .row
        pop     de
        pop     bc
        push    bc
        push    de
        sla     c                       ; f - 1 free: bit f
        call    .row
        pop     de
        pop     bc
        srl     c
.row:   ld      hl,ROW
        jr      MASK

; SPREAD: A = the files beside those of A
SPREAD: push    bc
        ld      c,a
        add     a,a
        srl     c
        or      c
        pop     bc
        ret

; PIECE: the weight at DE for piece A on the squares C of RANK. PAWN: for a pawn. PAWNW: the weight in E, D.
PAWN:   xor     a
PIECE:  inc     c
        dec     c
        ret     z
        ld      h,0                     ; HL = RTTAB + 128 a + 8 RANK
        srl     a
        rr      h
        ld      l,h
        ld      h,a
        ld      a,(RANK)
        add     a,a
        add     a,a
        add     a,a
        or      l
        ld      l,a
        ld      a,h
        add     a,RTTAB >> 8
        ld      h,a
; MASK: the weight at DE (middle game, end game) on the squares C of the rank at HL
MASK:   ld      a,(de)
        ld      b,a
        inc     de
        ld      a,(de)
        ld      e,a
        ld      d,b
MASKW:  inc     c
        dec     c
        ret     z
.m:     srl     c
        jr      nc,.n
        ld      a,(hl)
        add     a,d
        ld      (hl),a
        set     6,l
        ld      a,(hl)
        add     a,e
        ld      (hl),a
        res     6,l
.n:     inc     l
        inc     c
        dec     c
        jr      nz,.m
        ret
PAWNW:  ld      a,e                     ; (E = middle game, D = end game as read from memory)
        ld      e,d
        ld      d,a
        ld      a,(RANK)
        add     a,a
        add     a,a
        add     a,a
        ld      l,a
        ld      h,RTTAB >> 8
        jr      MASKW

; COLS: ROW onto the eight ranks of the piece at HL, then ROW = 0
COLS:   ld      de,ROW
        call    .half
        ld      de,ROW + 40h
.half:  ld      b,8
.f:     push    bc
        ld      a,(de)
        ld      c,a
        xor     a
        ld      (de),a
        inc     e
        or      c
        jr      z,.skip
        ld      b,8
        push    hl
.r:     ld      a,(hl)
        add     a,c
        ld      (hl),a
        ld      a,l
        add     a,8
        ld      l,a
        djnz    .r
        pop     hl
.skip:  inc     l
        pop     bc
        djnz    .f
        ld      a,l                     ; on to the end game's table
        add     a,38h
        ld      l,a
        ret

; BISHOPS: (own pawns on the square's colour) x W_BAD + (enemy pawns on it) x W_GOOD, for both colours
BISHOPS:
        ld      c,0AAh                  ; squares with file + rank odd: on rank 0 the files 1, 3, 5, 7
        call    .one
        ld      c,55h
.one:   push    bc
        ld      hl,OWN
        call    COUNT
        ld      hl,W_BAD_BISHOP
        ld      de,0                    ; D, E = the sums
        call    .times
        pop     bc
        push    bc
        push    de
        ld      hl,OPP
        call    COUNT
        pop     de
        ld      hl,W_GOOD_BISHOP
        call    .times
        pop     bc
        ld      hl,RTTAB + 3 * 128
        ld      b,8
.r:     push    bc
        push    hl
        call    MASKW
        pop     hl
        pop     bc
        ld      a,l
        add     a,8
        ld      l,a
        ld      a,c
        cpl
        ld      c,a
        djnz    .r
        ret
.times: or      a                       ; D, E += A x the weight at HL
        ret     z
        ld      b,a
.t:     ld      a,d
        add     a,(hl)
        ld      d,a
        inc     hl
        ld      a,e
        add     a,(hl)
        ld      e,a
        dec     hl
        djnz    .t
        ret
COUNT:  ld      de,800h                 ; A = the pawns of the 8 ranks at HL on the colour C (its rank 0)
.r:     ld      a,(hl)
        inc     l
        and     c
.b:     jr      z,.n
        inc     e
        ld      b,a                     ; drop the lowest set bit
        dec     a
        and     b
        jr      .b
.n:     ld      a,c
        cpl
        ld      c,a
        dec     d
        jr      nz,.r
        ld      a,e
        ret

COPY:   push    hl                      ; 8 bytes HL -> BC, upwards; keeps HL, DE
        push    de
        ld      d,b
        ld      e,c
        ld      bc,8
        ldir
        pop     de
        pop     hl
        ret
FLIP:   push    hl                      ; the same, BC downwards
        push    de
        ld      d,8
.f:     ld      a,(hl)
        ld      (bc),a
        inc     l
        dec     c
        dec     d
        jr      nz,.f
        pop     de
        pop     hl
        ret

;------------------------------------------------------------------------------
; MOBIL (FRTM) - the reach of a knight, a bishop, a rook and a queen with only the pawns as
; blockers: on each square no pawn holds, the squares the piece would reach there, less those
; of own pawns and those an enemy pawn attacks, times W_MOB on the piece's two tables.
;
; It is mobility as far as the root's pawns decide it; the pieces' own blocking is left out, so
; the search pays nothing a node. A logistic fit on 16,079 quiet positions of Xaver's own
; games, judged by Stockfish (21 December 2026, held out by game), found about 6 centipawns a
; square in both phases. A queen's reach is the bishop's plus the rook's.
;
; OKM and BLK hold a rank a byte, bit = file: the squares that count, the pawns of either side.
; Two empty ranks lie beyond either end of OKM for the knight, one full rank beyond either end
; of BLK for the rays; BLK is OKM + 10h, so SET 4,L goes from one to the other. A file step is
; ADD A,A or SRL A on the file's bit, which leaves 0 past the board's edge.
;------------------------------------------------------------------------------
        IF RTMOB
OKM     EQU     RTNEW + 22h             ; RTNEW + 20h .. 3Fh: past the key, below TERMS's masks
BLK     EQU     OKM + 10h
        ASSERT  ((OKM - 2) & 0F0h) = ((OKM + 9) & 0F0h) && (OKM & 10h) = 0

MOBIL:  ld      hl,OKM - 2
        ld      b,12
.z:     ld      (hl),0
        inc     l
        djnz    .z
        ld      a,0FFh
        ld      (BLK - 1),a
        ld      (BLK + 8),a
        ld      ix,OWN
        ld      l,OKM & 0FFh
        ld      b,8
.r:     ld      a,(ix + OPP - OWN + 1)  ; the enemy pawns of the rank above attack this one
        call    SPREAD
        or      (ix + 0)
        cpl
        ld      (hl),a
        set     4,l
        ld      a,(ix + 0)
        or      (ix + OPP - OWN)
        ld      (hl),a
        res     4,l
        inc     l
        inc     ix
        djnz    .r
        xor     a
        ld      (MSQ),a
        ld      l,OKM & 0FFh
.rank:  ld      c,1
.file:  set     4,l
        ld      a,(hl)
        res     4,l
        and     c
        jr      nz,.next                ; a pawn stands here, no piece can
        call    KNIGHT
        ld      de,RTTAB + 1 * 128
        call    ADDMOB
        ld      ix,DIRS
        call    SLIDE                   ; the rook's four rays
        push    bc
        ld      de,RTTAB + 4 * 128
        call    ADDMOB
        call    SLIDE                   ; the bishop's
        ld      de,RTTAB + 3 * 128
        call    ADDMOB
        pop     de                      ; D = the rook's reach
        ld      a,b
        add     a,d
        ld      b,a
        ld      de,RTTAB + 5 * 128
        call    ADDMOB
.next:  ld      a,(MSQ)
        inc     a
        ld      (MSQ),a
        sla     c
        jr      nz,.file
        inc     l
        cp      64
        jr      nz,.rank
        ret

; KNIGHT: B = the squares that count among the knight's eight from the square (rank row HL, file bit C). Keeps C, HL.
KNIGHT: ld      b,0
        ld      a,c
        call    SPREAD
        ld      e,a                     ; files f - 1 and f + 1, on ranks r - 2 and r + 2
        ld      a,c
        add     a,a
        add     a,a
        ld      d,a
        ld      a,c
        rrca
        rrca
        and     3Fh
        or      d
        ld      d,a                     ; files f - 2 and f + 2, on ranks r - 1 and r + 1
        dec     l
        dec     l
        ld      a,(hl)
        and     e
        call    BITS2
        inc     l
        ld      a,(hl)
        and     d
        call    BITS2
        inc     l
        inc     l
        ld      a,(hl)
        and     d
        call    BITS2
        inc     l
        ld      a,(hl)
        and     e
        call    BITS2
        dec     l
        dec     l
        ret
BITS2:  ret     z                       ; B += the bits of A, at most two; Z from the AND before
        inc     b
        push    de
        ld      d,a
        dec     a
        and     d
        pop     de
        ret     z
        inc     b
        ret

; SLIDE: B = the squares that count on the four rays at IX (IX advances past them) from the square (HL, C). Keeps C, HL.
SLIDE:  ld      b,0
        ld      d,4
.d:     ld      a,(ix + 0)
        ld      (RAYF),a
        ld      a,(ix + 1)
        ld      (RAYF + 1),a
        ld      a,(ix + 2)
        ld      (RAYR + 1),a
        inc     ix
        inc     ix
        inc     ix
        push    hl
        ld      a,c
        call    RAY
        pop     hl
        dec     d
        jr      nz,.d
        ret
RAY:                                    ; A = the file's bit; the step's two instructions written in
RAYF:   nop                             ; the file: NOP NOP, ADD A,A NOP or SRL A
        nop
        or      a
        ret     z                       ; past the edge
        ld      e,a
        ld      a,l
RAYR:   add     a,0                     ; the rank: 0, 1 or -1
        ld      l,a
        ld      a,(hl)
        and     e
        jr      z,.n
        inc     b
.n:     set     4,l
        ld      a,(hl)
        res     4,l
        and     e
        ld      a,e
        jr      z,RAY                   ; no pawn on this square: on
        ret
DIRS:   DB      87h, 0, 0,  0CBh, 3Fh, 0,  0, 0, 1,  0, 0, 0FFh                 ; rook: right, left, up, down
        DB      87h, 0, 1,  0CBh, 3Fh, 1,  87h, 0, 0FFh,  0CBh, 3Fh, 0FFh       ; bishop: the four diagonals

; ADDMOB: B x W_MOB onto the square MSQ of the table at DE (middle game; end game at + 64). Keeps BC, HL.
ADDMOB: inc     b
        dec     b
        ret     z
        push    hl
        push    bc
        ld      a,(MSQ)
        add     a,e                     ; (E is 0 or 80h: no carry)
        ld      l,a
        ld      h,d
        ld      de,(W_MOB)              ; E = middle game, D = end game
        ld      c,b
        xor     a
.m:     add     a,e
        djnz    .m
        add     a,(hl)
        ld      (hl),a
        set     6,l
        ld      b,c
        xor     a
.e:     add     a,d
        djnz    .e
        add     a,(hl)
        ld      (hl),a
        pop     bc
        pop     hl
        ret
MSQ:    DB      0
        ENDIF

;------------------------------------------------------------------------------
; WRITE - RTTAB to the side's value pages: base + byte, black's negated and its ranks turned round
;------------------------------------------------------------------------------
WRITE:  ld      a,(COL)
        or      a
        ld      hl,0800h                ; H = the step from row to row, L = NOP
        ld      b,0                     ; the first row
        jr      z,.w1
        ld      hl,0E82Fh               ; black: -18h, CPL
        ld      b,70h
.w1:    ld      a,h
        ld      (WSTEP),a
        ld      a,b
        ld      (WFIRST),a
        ld      a,l
I       = 0
        DUP     8
        ld      (WCELL + I * CELL + 1),a
I       = I + 1
        EDUP
        ld      a,(COL)
        or      a
        ld      hl,RBASE
        jr      z,.w2
        ld      hl,RBASE + 24
.w2:    ld      (WBASE),hl
        ld      hl,RTTAB
        ld      a,1
.piece: ld      (WCODE),a
        ld      c,a
        ld      a,(COL)
        or      c
        push    af
        add     a,VTH
        call    .table
        pop     af
        add     a,VT2H
        call    .table
        ld      a,(WCODE)
        inc     a
        cp      4
        jr      nz,.w3
        inc     a
.w3:    cp      8
        jr      nz,.piece
        ret

.table: ld      d,a                     ; D = the page, HL = the 64 bytes
        push    hl
        ld      hl,(WBASE)
        ld      c,(hl)
        inc     hl
        ld      b,(hl)                  ; BC = the base
        inc     hl
        ld      (WBASE),hl
        pop     hl
        ld      ixl,8
        ld      a,(WFIRST)
        ld      e,a
WROW:
WCELL:
        DUP     8
        ld      a,(hl)
        nop                             ; CPL for black
        add     a,c
        ld      (de),a
        ld      a,b
        adc     a,0
        set     3,e
        ld      (de),a
        res     3,e
        inc     e
        inc     hl
        EDUP
CELL    EQU     14                      ; (a label of its own: the local ones end here)
        ASSERT  $ - WCELL = 8 * CELL
        ld      a,(WSTEP)
        add     a,e
        ld      e,a
        dec     ixl
        jp      nz,WROW
        ret
WSTEP:  DB      0
WFIRST: DB      0
WCODE:  DB      0
WBASE:  DW      0

COL:    DB      0                       ; 0 white, 8 black
EKING:  DB      0
RANK:   DB      0
FOWN:   DB      0
FOPP:   DB      0
SOWN:   DB      0
SOPP:   DB      0
FREE:   DB      0
DEFEND: DB      0
AHOWN:  DB      0
AHOPP:  DB      0
PASS:   DB      0

        INCLUDE "rtweights.inc"         ; RBASE (white's 12 words, black's 12) and the W_ pairs: middle game, end game
RTEND:
        ASSERT  RTEND <= MVLIM, "rtfill.asm overflows the move stack"
        SAVEBIN "rtfill.bin", RTRUN, RTEND - RTRUN
