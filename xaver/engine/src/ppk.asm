;==============================================================================
; ppk.asm - the passers' king terms (FPPK, PEND, FPPC), run from PKRT
;
; Room. With these options the routines below do not fit the program window
; under 3000h, and PPEV calls them only in end games. They therefore travel in
; the file in the lower halves of ZB2's pages for the piece codes 1, 2 and 3
; (3100h-317Fh, 3200h-327Fh, 3300h-335Fh: zeros in the file, VTINIT's
; end-game values at run time), and INIT1 copies them end to end to PKRT
; (4E20h-4F7Fh, RAM the engine owns and no longer uses; the history rows
; start at 4F80h) before VTINIT overwrites them (PPCP, init1.asm). Each half
; holds whole routines.
;==============================================================================

        ORG     ZB2 + 100h              ; chunk 0: page 1's lower half, run at PKRT
        DISP    PKRT
;------------------------------------------------------------------------------
; PKONE (FPPK; CalcSim Chess C64's end-game term "pk23", PKOFS 3, PKRAT 2): DE (white's view) += the kings'
; proximity term of the passed pawn in slot C: S = its stop square (one rank ahead), r = S's rank counted from the
; pawn's side (0-7); for r > PKOFS, k x 2^(r - PKOFS) with k = 2 dist(Black's king, S) - dist(White's king, S) for
; a white passer and dist(Black's king, S) - 2 dist(White's king, S) for a black one (the defender's king counts
; twice), dist the king distance. The idea is the classical one (R. Fine, Basic Chess Endings, 1941): a passer is
; worth most when its own king escorts it and the enemy king is far from its path; the form here weighs the
; distances by powers of two. In: C (slot), DE.
; Out: DE. Keeps C; clobbers A, B, H, L.
;------------------------------------------------------------------------------
PKONE:  ld      h,PLISTH
        ld      l,c
        ld      a,(hl)                  ; the pawn's square
        bit     4,c
        jr      nz,.bk
        add     a,10h                   ; White's: the stop square one rank up
        ld      b,a
        jr      .r
.bk:    sub     10h                     ; Black's: one rank down
        ld      b,a
        xor     70h                     ; its rank counted from Black's side
.r:     rrca
        rrca
        rrca
        rrca
        and     7
        sub     PKOFS + 1
        ret     c                       ; r <= PKOFS: no term
        inc     a                       ; the shift r - PKOFS, 1-4
        IF PEND & 2
        call    PKSQ                    ; (PEND bit 1) the rule of the square; A = the shift again
        ENDIF
        push    de
        push    af
        ld      a,(PLIST+16)
        call    KDIST
        ld      l,a                     ; dist(Black's king, S)
        ld      a,(PLIST)
        call    KDIST
        ld      h,a                     ; dist(White's king, S)
        bit     4,c
        jr      nz,.b2
        sla     l                       ; White's passer: Black's king twice
        jr      .k
.b2:    sla     h                       ; Black's passer: White's king twice
.k:     ld      a,l
        sub     h                       ; k, -14 .. 14
        ld      l,a
        rla
        sbc     a,a
        ld      h,a                     ; HL = k
        pop     af
        ld      b,a
.sh:    add     hl,hl
        djnz    .sh
        pop     de
        add     hl,de
        ex      de,hl
        ret
        ASSERT  $ <= PKRT + 128, "ppk.asm chunk 0 outgrows its half page"
        ENT
        ORG     ZB2 + 200h              ; chunk 1: page 2's lower half, run at PKRT + 128
        DISP    PKRT + 128
        IF FPPC
; PPADD (FPPC): slot C onto PPLST (a count, then the slots; one page). Clobbers A, H, L.
PPADD:
        IF FPST
        ld      hl,(PPSP)
        ld      a,l
        or      8
        ld      l,a
        ELSE
        ld      hl,PPLST
        ENDIF
        inc     (hl)
        ld      a,(hl)
        add     a,l
        ld      l,a
        ld      (hl),c
        ret
        ENDIF
; KDIST: A = the king distance between square A and square B (max of the file and the rank difference).
; Clobbers D, E.
KDIST:  ld      d,a
        and     7
        ld      e,a
        ld      a,b
        and     7
        sub     e
        jr      nc,.f
        neg
.f:     ld      e,a
        ld      a,d
        rrca
        rrca
        rrca
        rrca
        and     7
        ld      d,a
        ld      a,b
        rrca
        rrca
        rrca
        rrca
        and     7
        sub     d
        jr      nc,.g
        neg
.g:     cp      e
        ret     nc
        ld      a,e
        ret
        IF PEND & 1
; PENDA (PEND bit 0): in a pawn ending (PHASE 0), DE = (white's pawns - black's) x 2^PESS; else DE stays 0.
; Clobbers A, H, L.
PENDA:  ld      a,(PHASE)
        or      a
        ret     nz
        ld      h,EPCNH
        ld      l,EPCNL+1
        ld      a,(hl)
        ld      l,EPCNL+9
        sub     (hl)                    ; -8 .. 8
        ld      e,a
        rla
        sbc     a,a
        ld      d,a
        ex      de,hl
        REPT    PESS
        add     hl,hl
        ENDR
        ex      de,hl
        ret
        ENDIF
        IF FPPC
; PPKQ (FPPC): DE += PKONE of each passer kept in PPLST; the kept term's king key. Clobbers A, B, C, H, L.
PPKQ:
        IF FPST
        ld      hl,(PPSP)
        ld      a,l
        or      8
        ld      l,a
        ELSE
        ld      hl,PPLST
        ENDIF
        ld      b,(hl)
        inc     b
        jr      .k2
.k1:    inc     l
        ld      c,(hl)
        push    hl
        push    bc
        call    PKONE
        pop     bc
        pop     hl
.k2:    djnz    .k1
        IF !FPST
        ld      a,(PLIST)               ; the kings (and the side to move) the kept term is made for
        ld      (PKKW),a
        ld      a,(PLIST+16)
        ld      (PKKB),a
        IF PEND & 2
        ld      a,(STM)
        ld      (PKST),a
        ENDIF
        ENDIF
        ret
        ENDIF
        ASSERT  $ <= PKRT + 256, "ppk.asm chunk 1 outgrows its half page"
        ENT
        IF PEND & 2
        ORG     ZB2 + 300h              ; chunk 2: page 3's lower half, run at PKRT + 256 (96 bytes, to 4F7Fh)
        DISP    PKRT + 256
; PKSQ (PEND bit 1; PKONE: A = the shift, B = S, C = the slot, DE; out: DE, A = the shift): the rule of the square in a pawn ending (R. Fine, Basic Chess Endings, 1941): the pawn needs
; n = 8 - r moves to queen (r = the stop square's relative rank, r > PKOFS: no double step to count); the defending
; king, d = dist(its king, the queening square Q), catches it when d <= n, or d <= n + 1 when the defender is to move.
; Otherwise D gains PEQH for the pawn's side (PEQH x 256 cp). Own king in the way and pins are not seen.
; Unlike CalcSim Chess C64, the kept term's key holds the side to move (PKST): with kings and pawns alone, a king's triangle
; can bring back the same placement with the other side to move, and the kept term would then be stale.
PKSQ:   ld      l,a                     ; L = the shift
        ld      a,(PHASE)
        or      a
        jr      nz,.pq9
        push    bc                      ; B = S, C = the slot
        push    de
        push    hl
        ld      a,8 - PKOFS
        sub     l
        ld      h,a                     ; H = n (KDIST keeps H)
        ld      a,b
        and     7                       ; Q: S's file on the queening rank
        bit     4,c
        jr      nz,.pqb
        or      70h
        ld      b,a
        ld      a,(PLIST+16)            ; White's passer: Black's king defends
        jr      .pqd
.pqb:   ld      b,a
        ld      a,(PLIST)               ; Black's passer: White's king
.pqd:   call    KDIST                   ; A = d
        sub     h
        ld      h,a                     ; H = d - n
        ld      a,c
        rrca
        and     8                       ; the pawn's colour as STM counts it (0, 8)
        ld      l,a
        ld      a,(STM)
        xor     l
        ld      a,h
        jr      z,.pqm                  ; the pawn's side moves: escapes if d - n >= 1
        dec     a                       ; the defender moves: escapes if d - n - 1 >= 1
.pqm:   pop     hl
        pop     de
        pop     bc
        dec     a
        jp      m,.pq9                  ; caught
        ld      a,d
        bit     4,c
        jr      nz,.pqk
        add     a,PEQH
        jr      .pqs
.pqk:   sub     PEQH
.pqs:   ld      d,a
.pq9:   ld      a,l                     ; A = the shift again
        ret
        ASSERT  $ <= PKRT + 256 + 96, "ppk.asm chunk 2 outgrows 4F20h-4F7Fh"
        ENT
        ENDIF
