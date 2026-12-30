; xnet48.asm - the network's value on the ZX Spectrum 48K (FNET 2, MACH 1): two views of 8 sums, made when a node asks for them.
;
; The idea is that of xnetzx.asm: a sum is the parent's, less the leaving row, plus the coming one, and goes straight into the table of
; products; only a ply whose child asks keeps its sums. What differs is what 48 KB ask for: all 8 sums share one table, the men's worth is
; counted apart (MATV), and the rows lie in the 24 pages that the value tables and their keys had.
;
;   Rows:   12 men x 64 squares x 8 sums. Sum k has three pages in a row, ORDER[k] + 1, 2, 3, with ORDER = E0h, E4h, ECh, E8h, B8h, BCh, B4h, B0h:
;           from one sum to the next one bit of H changes, once three (NEXTP). Page + 1 holds White's N B R K, + 2 Black's, + 3 the queens and
;           pawns (White Q, Black Q, White P, Black P); L = 40h x the man's place in his four + 8 x rank + file. The two rows of a quiet move share H.
;           White's pawn on the first rank does not exist: 84h in page + 3 is the sum of the empty board.
;   Table:  XTAB, a page: the product of a sum's clipped value. The sums 2 and 5 count the other way round, so that one weight serves all; four
;           entries, one of them taken away from XTOP, fit in a byte.
;   Sums:   SUMS, 16 bytes a level (White's view, Black's) for 24 levels; the last place is shared by all deeper ones, whose sums are made from the board.
;   N48X:   10 sums. Sums 8 and 9 have their rows in 62h-64h and 65h-67h, their places in page 68h, 16 levels then; the ninth counts the other way.
;   N48M:   a view is mirrored so that its own king stands on files a to d. The files count 0 1 2 3 7 6 5 4 in a row's place, so turning the board is
;           L XOR 4, and 4 is the bit of the king's square that asks for it. The masks stand in the code (NMASK); a level's sums remember theirs in
;           XPG, 0Ch behind the level's place. Asked with other masks than those of the level it starts from, a level is made from the board.
;           A king that went across and back is none: his row in between comes and leaves again.
;   N48Y:   12 sums. The sums 10 and 11 have their rows in 5Fh-61h and D4h-D6h (core.asm); the last counts the other way.
;   In:     NETV: A = the levels that wait (0: C's own sums stand), C = the level. NETV1: HL = the record of the one level that waits.
;   Out:    HL, the value for White in units of XTAB. Clobbers all but IY.
        MODULE  NX
WIN     EQU     0E0h
RF      EQU     MFROM - CASTL
XTAB    EQU     RB + 3600h              ; F600h
SUMS    EQU     RB + 3700h              ; F700h-F87Fh
        IF N48M
NSLOTS  EQU     12                      ; (one question in 500 comes from deeper)
        ELSEIF N48X
NSLOTS  EQU     16
        ELSE
NSLOTS  EQU     24
        ENDIF
        IF N48M
LASTR   EQU     SUMS + 0E0h
        ELSE
LASTR   EQU     SUMS + 180h
        ENDIF
                                        ; the rows of one level: +0 the kind (WHERE), then L of each man: +4 in White's view, +14h in Black's; + 8: H
        IF N48X
XPG     EQU     68h                     ; sums 8 and 9 of every place: at L = the place's + 8 in this page, where 8 steps from the first sum lead
        IF N48M
RUNS    EQU     SUMS + 100h             ; the men as code (REFV)
RUNE1   EQU     RUNS + 52
RUNB    EQU     RUNE1 + 3
RUNE2   EQU     RUNB + 52
        IF N48Z
TEMP    EQU     SUMS + 0C0h             ; (its sums from 8 on: behind the places' in XPG)
XFREE   EQU     RUNE2 + 1
        ELSE
TEMP    EQU     RUNE2 + 1               ; (its sums from 8 on lie between the places' in XPG)
        ASSERT  (TEMP & 0Fh) = 0Ch
        ENDIF
        ASSERT  NSLOTS << 4 <= LOW LASTR
        IF N48Z
XMPG    EQU     DIRTH                   ; (XPG's 16 bytes a level hold sums. In DIRT, by the difference of two squares + 77h, no difference ends in 0Fh)
XMASK   EQU     0Fh
        ELSE
XMPG    EQU     XPG
XMASK   EQU     0Ch
        ENDIF
                                        ; in XPG behind a level's place: White's mask + 2 x Black's
        ELSE
TEMP    EQU     LASTR + 22h
        ENDIF
        ELSE
TEMP    EQU     LASTR + 20h             ; 8 sums on the way
        ENDIF
SQL     EQU     INBUF                   ; by 0x88 square: 8 x rank + file; SQL + 80h: the same with the board upside down
NSTRT   EQU     (WIN + 3) * 100h + 84h
OFFSET  EQU     96 + 32 * N48M          ; what a sum's byte adds: mirrored sums reach from -134 to 141 with many queens, and may not run round
        IF N48Z
XSTAT   EQU     XFREE
        ELSE
XSTAT   EQU     TEMP + 8                ; end of what is used here
        ENDIF
        ASSERT  LOW XTAB = 0 && LOW SUMS = 0 && (LOW LASTR & 1Fh) = 0 && LOW SQL = 0 && LOW UNDO = 0 && RF = 0Ch && MCAP = CASTL + 7
        ASSERT  XSTAT <= ZGK && VTH = WIN && ZB2H = 0B0h && (UNDO & 0F00h) = 0

        MACRO   NEXTP N                 ; H: from sum N's page to the next one's
        IF N = 0 || N = 4
        set     2,h
        ENDIF
        IF N = 1
        set     3,h
        ENDIF
        IF N = 2 || N = 6
        res     2,h
        ENDIF
        IF N = 3
        set     4,h
        res     6,h
        ENDIF
        IF N = 5
        res     3,h
        ENDIF
        IF N48Z
        IF N = 7                        ; 0B0h + n to 0C6h + n. All of these but the steps of 3 lose A
        ld      a,h
        add     a,0C6h - 0B0h
        ld      h,a
        ENDIF
        IF N = 8 || N = 11 || N = 13    ; to 0C9h + n, 0F2h + n, 64h + n
        inc     h
        inc     h
        inc     h
        ENDIF
        IF N = 9                        ; to 0DCh + n
        ld      a,h
        add     a,0DCh - 0C9h
        ld      h,a
        ENDIF
        IF N = 10                       ; to 0EFh + n
        ld      a,h
        add     a,0EFh - 0DCh
        ld      h,a
        ENDIF
        IF N = 12                       ; to 61h + n
        ld      a,h
        sub     0F2h - 61h
        ld      h,a
        ENDIF
        IF N = 14                       ; to 7Dh + n
        ld      a,h
        add     a,7Dh - 64h
        ld      h,a
        ENDIF
        ELSE
        IF N = 7                        ; (N48X) 0B0h + n to 61h + n, n = 1, 2, 3. A is lost
        ld      a,h
        sub     0B1h - 62h
        ld      h,a
        ENDIF
        IF N = 8                        ; to 64h + n
        inc     h
        inc     h
        inc     h
        ENDIF
        IF N = 9                        ; (N48Y) to 5Eh + n
        ld      a,h
        sub     64h - 5Eh
        ld      h,a
        ENDIF
        IF N = 10                       ; to D3h + n
        ld      a,h
        add     a,0D3h - 5Eh
        ld      h,a
        ENDIF
        ENDIF
        ENDM

        MACRO   XSUM                    ; DE += A
        add     a,e
        ld      e,a
        adc     a,d
        sub     e
        ld      d,a
        ENDM

; the sum in A, number N of the view: its product into C', after four of them into the total DE'
        MACRO   XENT N
        IF FNSA
        exx                             ; B' = the table's page, D' = 0, E' = the four so far, HL' = the total. The sums 8 to 11 and 15 count the other
        ld      c,a                     ; way: a view gains 255 + XTOP by that, and the two views' cancel
        ld      a,(bc)
        IF N = 15
        sub     e
        cpl
        add     a,XTOP + 1
        ELSEIF (N & 3) != 0
        add     a,e
        ENDIF
        IF N = 11
        cpl
        ENDIF
        ld      e,a
        IF (N & 3) = 3
        add     hl,de
        ENDIF
        IF N < 15
        exx
        ENDIF
        ELSE
        exx
        ld      l,a
        ld      a,c
        IF N = 2 || N = 5 || N = 8 || N = 11 || N = 14
        sub     (hl)
        ELSE
        add     a,(hl)
        ENDIF
        IF N = 3 || N = 7 || N = 9 + 2 * (N48Y + N48Z)
        XSUM                            ; four of them: into the total
        IF N = 7 && (N48Y || N48Z)
        ld      a,2 * XTOP              ; (two of the next four are taken away)
        ELSE
        ld      a,XTOP
        ENDIF
        ENDIF
        ld      c,a
        exx
        ENDIF
        ENDM

; (N48Z) the last sum of a view: the callers add its four to the total, in the second set
        MACRO   XLAST
        IF FNSA
        XENT    15
        ELSE
        exx
        ld      l,a
        ld      a,c
        add     a,(hl)
        ENDIF
        ENDM

        MACRO   X48L
; RECORD: HL = the record of level A (1 up). PLACE: DE = the sums of level A. Clobber A.
RECORD: dec     a
        rlca
        rlca
        rlca
        rlca
        ld      l,a
        and     0Fh
        add     a,HIGH UNDO
        ld      h,a
        ld      a,l
        and     0F0h
        ld      l,a
        ret
PLACE:  rlca
        rlca
        rlca
        rlca
        ld      e,a
        and     0Fh
        add     a,HIGH SUMS
        ld      d,a
        ld      a,e
        and     0F0h
        ld      e,a
        ret
        ENDM
        MACRO   X48A                    ; the value
NETV:   or      a
        IF FNQM
        jp      z,.stand
        ELSE
        jr      z,.stand
        ENDIF
        ld      b,a
.next:  dec     b
        jr      z,.last
        push    bc
        ld      a,c
        sub     b
        call    RECORD
        IF N48M
        ld      a,l
        or      RF
        ld      l,a
        set     7,(hl)                  ; its sums stand
        and     0F0h
        ld      l,a
        ENDIF
        call    KEEP
        pop     bc
        jr      .next
.last:  ld      a,c
        call    RECORD
NETV1:
        IF FNQM
; A quiet move: his rows go straight into the registers, Black's view first, White's meanwhile in the code of QTAIL
        ld      a,l
        or      RF + 2
        ld      l,a
        ld      a,(hl)                  ; the flag
        and     0C7h
        jr      nz,.slow
        inc     l
        ld      e,(hl)                  ; E = the man
        dec     l
        dec     l
        ld      b,(hl)                  ; B = to
        dec     l
        ld      c,(hl)                  ; C = from
        ld      a,l
        sub     RF - 7
        ld      l,a
        ld      a,(hl)                  ; a man taken?
        or      a
        JRF      z,.quiet
        IF FNWH
        ex      af,af'                  ; a capture: ROWS from where the record is read
        ld      a,l
        and     0F0h
        ld      l,a
        call    ROWSIN
        JRF     .value
        ENDIF
.slow:  ld      a,l
        and     0F0h
        ld      l,a
        JRF      .rows
.quiet: ld      a,l
        and     0F0h
        ld      l,a
        ld      a,h
        add     a,HIGH SUMS - HIGH UNDO
        ld      h,a
        push    hl                      ; the parent's sums
        ld      d,HIGH MANT
        ld      h,HIGH SQL
        ld      l,b
        ld      a,(de)
        add     a,(hl)
QMCW:   xor     0
        ld      (QROWS + 1),a
        ld      l,c
        ld      a,(de)
        add     a,(hl)
QMLW:   xor     0
        ld      (QROWS + 2),a
        set     4,e
        ld      a,(de)
        ld      (QPAGE + 1),a
        set     5,e                     ; Black's view
        ld      a,(de)
        ex      af,af'
        res     4,e
        set     7,b
        set     7,c
        ld      l,b
        ld      a,(de)
        add     a,(hl)
QMCB:   xor     0
        ld      l,c
        ld      c,a
        ld      a,(de)
        add     a,(hl)
QMLB:   xor     0
        ld      b,a
        ex      af,af'
        ld      h,a
        ld      l,b
        pop     de
        push    de
        set     3,e
        exx
        ld      b,HIGH XTAB
        ld      d,0
        ld      hl,0
        exx
        call    VIEW + 3                ; (past its CALL MOVED)
        xor     a                       ; less Black's
        sub     l
        ld      l,a
        jp      QTAIL
.rows:
        ENDIF
        call    ROWS                    ; DE = the parent's sums
.value: push    de
        exx
        IF FNSA
        ASSERT  N48TK && N48Z
        ld      b,HIGH XTAB
        ld      d,0
        ld      hl,0
        ELSE
        ld      h,HIGH XTAB
        ld      de,0
        IF N48Z
        ld      c,XTOP
        ENDIF
        ENDIF
        exx
        set     3,e
        ld      hl,LASTR + 14h
        call    VIEW
        IF FNSA
        xor     a                       ; less Black's
        sub     l
        ld      l,a
        sbc     a,a
        sub     h
        ld      h,a
        ELSE
        IF N48Z
        XSUM
        ld      c,XTOP
        ELSE
        exx
        ENDIF
        xor     a                       ; less Black's
        sub     e
        ld      e,a
        sbc     a,a
        sub     d
        ld      d,a
        ENDIF
        exx
        pop     de
        ld      hl,LASTR + 4
        call    VIEW
        IF !FNSA
        IF N48Z
        XSUM
        ELSE
        exx
        ENDIF
        ex      de,hl
        ENDIF
        ret
.stand: ld      a,c                     ; no move: one row comes and leaves
        call    PLACE
        ld      hl,LASTR + 1Ch
        ld      b,(WIN + 1)
.s:     ld      (hl),b
        inc     l
        ld      (hl),b
        dec     l
        res     3,l
        ld      (hl),0
        inc     l
        ld      (hl),0
        ld      a,l
        sub     9
        ld      l,a
        cp      LOW LASTR + 0Ch         ; once more for White's view
        jr      z,.s
        ld      a,2
        ld      (LASTR),a
        jr      .value

        IF !N48Z
        X48L
        ENDIF
; ROWS: the rows of the move in the record HL, in LASTR; DE = the sums of the level before it
        IF FNWH
; ROWS: the rows of the move with the record HL in LASTR, DE = the parent's sums. Kinds and places: WHERE and ODD below. A plain move or
; capture goes straight through: B and C = the squares, DE = MANT's row of the man (+ 10h: his page, + 20h: Black's view), HL = SQL.
ROWS:   push    hl
        ld      a,l
        add     a,7
        ld      l,a
        ld      a,(hl)
        ex      af,af'                  ; A' = the man taken
        ld      a,l
        add     a,RF - 7
        ld      l,a
        ld      c,(hl)
        inc     l
        ld      b,(hl)
        inc     l
        ld      a,(hl)
        and     0C7h
        jr      nz,.odd
        res     7,c                     ; (NETV's mark: the sums of this level stand)
        inc     l
        ld      e,(hl)
ROWSAT: ld      d,HIGH MANT
        ld      h,HIGH SQL
        ld      l,b
        ld      a,(de)
        add     a,(hl)
NWCW:   xor     0
        ld      (LASTR + 4),a
        ld      l,c
        ld      a,(de)
        add     a,(hl)
NWLW:   xor     0
        ld      (LASTR + 5),a
        set     4,e
        ld      a,(de)
        ld      (LASTR + 0Ch),a
        set     5,e
        ld      a,(de)
        ld      (LASTR + 1Ch),a
        res     4,e
        set     7,b
        set     7,c
        ld      l,c
        ld      a,(de)
        add     a,(hl)
NWLB:   xor     0
        ld      (LASTR + 15h),a
        ld      l,b
        ld      a,(de)
        add     a,(hl)
NWCB:   xor     0
        ld      (LASTR + 14h),a
        ex      af,af'
        or      a
        jr      z,.q
        ld      e,a                     ; the man taken stood on the same square
        set     5,e
        ld      a,(de)
        add     a,(hl)
NWVB:   xor     0
        ld      (LASTR + 16h),a
        set     4,e
        ld      a,(de)
        ld      (LASTR + 1Eh),a
        res     5,e
        ld      a,(de)
        ld      (LASTR + 0Eh),a
        res     4,e
        res     7,l
        ld      a,(de)
        add     a,(hl)
NWVW:   xor     0
        ld      (LASTR + 6),a
        ld      a,3
        JRF      .k
.q:     ld      a,2
.k:     ld      (LASTR),a
.end:   pop     de
        ld      a,d
        add     a,HIGH SUMS - HIGH UNDO
        ld      d,a
        ret
.odd:   pop     ix
        push    ix
        ld      de,LASTR
        ld      h,HIGH SQL
        ld      b,HIGH MANT
        call    ODD
        jr      .end
ROWSIN: push    hl                      ; (NETV1) B, C, E and A' stand
        jp      ROWSAT
; NMASK's masks for ROWS (A = both, C = White's), then the others
NMSETW: push    af
        rra
        and     4
        ld      (NWCB + 1),a
        ld      (NWLB + 1),a
        ld      (NWVB + 1),a
        ld      a,c
        ld      (NWCW + 1),a
        ld      (NWLW + 1),a
        ld      (NWVW + 1),a
        pop     af
        jp      NMSET
        ELSE
ROWS:   push    hl
        push    hl
        pop     ix
        call    WHERE
        pop     de
        ld      a,d
        add     a,HIGH SUMS - HIGH UNDO
        ld      d,a
        ret
        ENDIF
; KEEP: the sums of the level after the record HL, made and kept
KEEP:   call    ROWS
        push    de
        IF N48M
        ld      a,e
        add     a,10h + XMASK
        ld      l,a
        ld      h,XMPG
        ld      a,(NMASKN + 1)
        ld      (hl),a
        ENDIF
        ld      hl,LASTR + 4
        call    .view
        pop     de
        set     3,e
        ld      hl,LASTR + 14h
.view:  ld      a,e
        add     a,10h
        exx
        ld      l,a
        exx
        ld      a,d
        adc     a,0
        exx
        ld      h,a
        exx
        call    MOVED
        IF !N48Z
        ld      l,b
        ENDIF
XK = 0
        REPT    4
        ld      a,(de)
        sub     (hl)
        ld      l,c
        add     a,(hl)
        inc     e
        NEXTP   XK
        exx
        ld      (hl),a
        inc     l
        exx
        ld      a,(de)
        add     a,(hl)
        ld      l,b
        sub     (hl)
        inc     e
        IF XK + 1 < 7
        NEXTP   XK + 1
        ENDIF
        exx
        ld      (hl),a
        inc     l
        exx
XK = XK + 2
        ENDR
        IF N48Z
        NEXTP   7
        ld      d,XPG
        ld      a,d
        exx
        ld      h,a
        exx
XK = 8
        REPT    4
        ld      a,(de)
        sub     (hl)
        ld      l,c
        add     a,(hl)
        exx
        ld      (hl),a
        inc     l
        exx
        inc     e
        NEXTP   XK
        ld      a,(de)
        add     a,(hl)
        ld      l,b
        sub     (hl)
        exx
        ld      (hl),a
        inc     l
        exx
        inc     e
        IF XK < 14
        NEXTP   XK + 1
        ENDIF
XK = XK + 2
        ENDR
        ELSEIF N48X
        NEXTP   7
        ld      d,XPG
        ld      a,d
        exx
        ld      h,a
        exx
        ld      a,(de)
        sub     (hl)
        ld      l,c
        add     a,(hl)
        inc     e
        NEXTP   8
        exx
        ld      (hl),a
        inc     l
        exx
        ld      a,(de)
        add     a,(hl)
        ld      l,b
        sub     (hl)
        exx
        ld      (hl),a
        exx
        ENDIF
        IF N48Y
        NEXTP   9
        exx
        inc     l
        exx
        inc     e
        ld      a,(de)
        sub     (hl)
        ld      l,c
        add     a,(hl)
        exx
        ld      (hl),a
        inc     l
        exx
        inc     e
        NEXTP   10
        ld      a,(de)
        add     a,(hl)
        ld      l,b
        sub     (hl)
        exx
        ld      (hl),a
        exx
        ENDIF
        ret
        ENDM

        MACRO   XROWA MASK              ; A = L of the man C (+ 20h: Black's view) on the square HL (+ 80h)
        ld      a,(bc)
        add     a,(hl)
        IF N48M
MASK:   xor     0
        ENDIF
        ENDM
        MACRO   XROWL MASK
        XROWA   MASK
        ld      (de),a
        ENDM
        MACRO   X48W
; WHERE: the rows of the move whose record is at IX, in LASTR. The kind: 2 quiet, 3 capture, 4 castling, 5 a pawn becomes a knight, a bishop
; or a rook, 6 the same with a capture (a queen's rows share the pawns' pages: 2 or 3). H = SQL's page all the way.
        IF FNWH
WLAST = $
        ld      l,(ix + RF + 1)
        ELSE
WHERE:  ld      de,LASTR
        ld      h,HIGH SQL
        ld      b,HIGH MANT
        ld      a,(ix + 7)
        add     a,0FFh                  ; CY: a man is taken
        ld      a,(ix + RF + 2)
        jr      c,.taker
        and     0C7h
        IF FNQM
        jp      nz,ODD
        ELSE
        JNEAR   nz,.odd
        ENDIF
        ld      a,2
        jr      MOVER
.taker: and     0C7h
        IF FNQM
        jp      nz,ODD
        ELSE
        JNEAR   nz,.odd
        ENDIF
        ld      a,3
        call    MOVER
        ld      c,(ix + 7)
        IF FNQM
WLAST = $
        ENDIF
.last:  ld      l,(ix + RF + 1)
        ENDIF
; the man C comes to the square L: his rows, in both views; C += 20h, E goes on by one
COMES:  XROWL   NMCW
        set     4,c
        set     3,e
        ld      a,(bc)
        ld      (de),a                  ; H
        set     5,c
        set     4,e
        ld      a,(bc)
        ld      (de),a                  ; H in Black's view
        res     4,c
        res     3,e
        set     7,l
        XROWL   NMCB
        res     4,e
        inc     e
        ret
MOVER:  ld      (de),a
        set     2,e
        ld      c,(ix + RF + 3)
        ld      l,(ix + RF + 1)
        call    COMES
        ld      l,(ix + RF)             ; he leaves 'from': the pages are the coming man's
        res     7,l
        res     5,c
        XROWL   NMLW
        set     5,c
        set     7,l
        set     4,e
        XROWL   NMLB
        res     4,e
        inc     e
        ret
        IF !FNQM
.odd:   add     a,a
        jr      c,.ep
        jp      m,.castle
        rrca                            ; a promotion
        ld      c,a
        xor     7
        jr      z,.q
        ld      a,3
.q:     add     a,2
        ld      l,a
        ld      a,(ix + 7)
        add     a,0FFh
        ld      a,l
        adc     a,0
        ld      (de),a
        set     2,e
        ld      a,(ix + RF + 3)
        and     8
        or      c
        ld      c,a
        ld      l,(ix + RF + 1)
        call    COMES
        ld      c,(ix + RF + 3)
        ld      l,(ix + RF)
        res     7,l
        call    COMES
        ld      a,(ix + 7)
        ld      c,a
        or      a
        jp      nz,.last
        ret
.ep:    ld      a,3
        call    MOVER
        ld      a,(ix + RF + 3)         ; the pawn taken: behind the square
        xor     8
        ld      c,a
        ld      a,(ix + RF + 1)
        res     3,a                     ; (the engine's mark)
        xor     10h
        ld      l,a
        jp      COMES
        ENDIF
        IF FNQM
WCASTL = $
        ENDIF
.castle: ld     a,4
        call    MOVER
        ld      a,(ix + RF + 3)
        and     8
        or      6
        ld      c,a
        ld      a,(ix + RF + 1)
        dec     a                       ; king's side: the rook from + 1 to - 1; queen's side: from - 2 to + 1
        bit     2,(ix + RF + 1)
        jr      nz,.k1
        add     a,2
.k1:    ld      l,a
        call    COMES
        res     5,c
        ld      a,(ix + RF + 1)
        inc     a
        bit     2,(ix + RF + 1)
        jr      nz,.k2
        sub     3
.k2:    ld      l,a
        jp      COMES
        ENDM

        MACRO   X48V                    ; one view
; VIEW: DE' += the products of the 8 sums that follow from those at DE by the rows at HL (LASTR + 4 or + 14h). H' = XTAB's page.
VIEW:   call    MOVED
        IF !N48Z                        ; (N48Z: the callers did)
        exx
        ld      c,XTOP
        exx
        ENDIF
        IF !N48Z
        ld      l,b
        ENDIF
XK = 0
        REPT    4
        ld      a,(de)
        sub     (hl)
        ld      l,c
        add     a,(hl)
        inc     e
        NEXTP   XK
        XENT    XK
        ld      a,(de)
        add     a,(hl)
        ld      l,b
        sub     (hl)
        inc     e
        IF XK + 1 < 7
        NEXTP   XK + 1
        ENDIF
        XENT    XK + 1
XK = XK + 2
        ENDR
        IF N48Z
        NEXTP   7
        ld      d,XPG
XK = 8
        REPT    4
        ld      a,(de)
        sub     (hl)
        ld      l,c
        add     a,(hl)
        inc     e
        XENT    XK
        NEXTP   XK
        ld      a,(de)
        add     a,(hl)
        ld      l,b
        sub     (hl)
        IF XK < 14
        XENT    XK + 1
        inc     e
        NEXTP   XK + 1
        ELSE
        XLAST
        ENDIF
XK = XK + 2
        ENDR
        ELSEIF N48X
        NEXTP   7
        ld      d,XPG
        ld      a,(de)
        sub     (hl)
        ld      l,c
        add     a,(hl)
        inc     e
        NEXTP   8
        XENT    8
        ld      a,(de)
        add     a,(hl)
        ld      l,b
        sub     (hl)
        XENT    9
        ENDIF
        IF N48Y
        NEXTP   9
        inc     e
        ld      a,(de)
        sub     (hl)
        ld      l,c
        add     a,(hl)
        XENT    10
        NEXTP   10
        inc     e
        ld      a,(de)
        add     a,(hl)
        ld      l,b
        sub     (hl)
        XENT    11
        ENDIF
        ret
        IF FNQM                         ; (NETV1) the rest of the change of sign, then White's view of the quiet move
QTAIL:  sbc     a,a
        sub     h
        ld      h,a
        exx
        pop     de
QROWS:  ld      bc,0
QPAGE:  ld      h,0
        ld      l,b
        jp      VIEW + 3
        ENDIF
        ENDM

        MACRO   X48O
TURNB:  ld      hl,TEMP                 ; TEMP = the sums at DE, every bit turned; DE = TEMP
        call    .eight
        ld      d,XPG
        ld      h,d
        call    .eight
        ld      de,TEMP
        ret
.eight: ld      b,8
.n:     ld      a,(de)
        cpl
        ld      (hl),a
        inc     e
        inc     l
        djnz    .n
        ret
        ENDM
        MACRO   X48P                    ; what is no quiet move
; MOVED: from the rows at HL and the sums at DE: H the first page, C the row that comes, B the one that leaves, DE the sums they work on
MOVED:  ld      a,(LASTR)
        cp      3
        IF FNWH
        jr      c,.quiet
        jr      nz,.more
        push    hl                      ; a capture: the man taken, then as a quiet move
        inc     l
        inc     l
        ld      a,(hl)
        set     3,l
        ld      h,(hl)
        ld      l,a
        call    TAKE
        pop     hl
        ELSE
        jr      nc,.more
        ENDIF
.quiet: ld      c,(hl)
        inc     l
        ld      b,(hl)
        set     3,l
        dec     l
        ld      h,(hl)
        IF N48Z
        ld      l,b                     ; (the first sum's order)
        ENDIF
        ret
.more:  push    hl
        pop     ix
        cp      4
        jr      z,.castle
        cp      5                       ; (5: no man taken)
        jr      z,.queen
        ld      l,(ix + 2)              ; the man taken
        ld      h,(ix + 10)
        call    TAKE
        IF !FNWH
        cp      3
        jr      z,.rest
        ENDIF
.queen: ld      l,(ix + 1)              ; a pawn becomes another man: two rows of different pages
        ld      h,(ix + 9)
        call    TAKE
        ld      l,(ix + 0)
        ld      h,(ix + 8)
        call    ADDR
        ld      bc,0
        ld      h,WIN + 1
        IF N48Z
        ld      l,b                     ; (the first sum's order)
        ENDIF
        ret
.castle: ld     l,(ix + 2)              ; the rook comes, the rook leaves, the king is a quiet move
        ld      h,(ix + 10)
        call    ADDR
        ld      l,(ix + 3)
        ld      h,(ix + 11)
        call    TAKE
.rest:  ld      c,(ix + 0)
        ld      b,(ix + 1)
        ld      h,(ix + 8)
        IF N48Z
        ld      l,b                     ; (the first sum's order)
        ENDIF
        ret
; TAKE: TEMP = the sums at DE less the row HL; DE = TEMP. Keeps the kind in A. ADDR: plus; A is lost.
TAKE:   ex      af,af'
        ld      bc,TEMP
XK = 0
        REPT    8
        ld      a,(de)
        sub     (hl)
        ld      (bc),a
        inc     e
        inc     c
        IF XK < 7
        NEXTP   XK
        ENDIF
XK = XK + 1
        ENDR
        IF N48Z
        NEXTP   7
        ld      b,XPG
        ld      d,b
XK = 8
        REPT    8
        ld      a,(de)
        sub     (hl)
        ld      (bc),a
        IF XK < 15
        inc     e
        inc     c
        NEXTP   XK
        ENDIF
XK = XK + 1
        ENDR
        ex      af,af'
        ld      de,TEMP
        ret
        ELSEIF N48X
        jp      TAKE2
        ELSE
        ex      af,af'
        ld      de,TEMP
        ret
        ENDIF
        IF N48Z
; a + b = not (not a - b)
ADDR:   push    hl
        call    TURNB
        pop     hl
        call    TAKE
        jp      TURNB
        ELSE
ADDR:   ld      bc,TEMP
        call    ADDTO
        ld      de,TEMP
        ret
; ADDTO: the 8 sums at DE plus the row HL to BC; DE and BC go on by 8
ADDTO:
XK = 0
        REPT    8
        ld      a,(de)
        add     a,(hl)
        ld      (bc),a
        inc     e
        inc     c
        IF XK < 7
        NEXTP   XK
        ENDIF
XK = XK + 1
        ENDR
        IF N48X
        jp      ADD2
        ELSE
        ret
        ENDIF
        ENDIF
        ENDM

        MACRO   X48R                    ; from the board
        IF N48M
; NREFR: the sums of place A from the men
NREFR:  call    PLACE
        call    NMASK
        ld      a,e
        add     a,XMASK
        ld      l,a
        ld      h,XMPG
        ld      a,(NMASKN + 1)
        ld      (hl),a
        call    REFV
        set     3,e
; REFV: one view's sums at DE (bit 3 of E: Black's) from the men; the empty board's sums are in the own king's rows. Keeps DE. The men become code,
; LD L,n / ADD A,(HL) for each, which every sum runs with its own page in H: the own officers up from RUNS, the own queens and pawns down from RUNE1,
; the other side's likewise between RUNB and RUNE2; the ends are linked as page + 1, + 2, + 3.
REFV:   push    de
        ld      a,(NMCW + 1)
        ld      c,0
        bit     3,e
        jr      z,.v
        ld      a,(NMCB + 1)
        ld      c,20h
.v:     ld      (SIDEM + 1),a
        ld      a,c
        ld      (SIDEC + 1),a
        rrca
        exx
        ld      l,a                     ; the own side's men first
        exx
        rlca
        add     a,a
        add     a,a
        ld      (SIDEA + 1),a
        ld      hl,RUNS
        ld      de,RUNE1
        call    SIDE
        ld      (hl),24h                ; INC H, JP RUNB
        inc     l
        ld      (hl),0C3h
        inc     l
        ld      (hl),LOW RUNB
        inc     l
        ld      (hl),d
        push    de
        ld      hl,RUNB
        ld      e,LOW RUNE2
        call    SIDE
        ld      (hl),24h                ; INC H, JP to the own queens and pawns
        inc     l
        ld      (hl),0C3h
        inc     l
        pop     bc
        ld      (hl),c
        inc     l
        ld      (hl),d
        ld      a,e
        ld      (RUNE1 + 1),a           ; (INIT1: JP there, RET at RUNE2)
        pop     de
        push    de
        exx
        ld      hl,PAGE1
        exx
        ld      b,8
        call    TURNS
        ld      d,XPG
        ld      b,2 + 2 * N48Y + 6 * N48Z
        call    TURNS
        pop     de
        ret
        ENDIF
        ENDM
        MACRO   X48T
TURNS:  exx
        ld      a,(hl)
        inc     hl
        exx
        ld      h,a
        xor     a
        call    RUNS
        ld      (de),a
        inc     e
        djnz    TURNS
        ret
        IF N48Z
PAGE1:  db      0E1h,0E5h,0EDh,0E9h,0B9h,0BDh,0B5h,0B1h,0C7h,0CAh,0DDh,0F0h,0F3h,62h,65h,7Eh
        ELSE
PAGE1:  db      0E1h,0E5h,0EDh,0E9h,0B9h,0BDh,0B5h,0B1h,62h,65h
        ENDIF
        IF N48Y
        db      5Fh,0D4h
        ENDIF
        ENDM
        MACRO   X48I
; SIDE: the 16 men from L' on as code, up from HL and down from DE. HL and DE behind them, L' at the other side's.
SIDE:   exx
        ld      h,HIGH PLIST
.man:   ld      a,(hl)
        inc     l
        or      a
        jp      m,.next                 ; taken
        ld      d,HIGH BRD
        ld      e,a
!SIDEA: or      0
        ld      b,a
        ld      a,(de)
        and     0Fh
!SIDEC: or      0
        ld      e,b
        ld      c,a
        ld      b,HIGH MANT
        ld      d,HIGH SQL
        ex      de,hl
        ld      a,(bc)
        add     a,(hl)
!SIDEM: xor     0
        ex      de,hl
        ld      e,a
        set     4,c
        ld      a,(bc)
        cp      WIN + 3
        ld      a,e
        exx
        jr      z,.down
        ld      (hl),2Eh
        inc     l
        ld      (hl),a
        inc     l
        ld      (hl),86h
        inc     l
        exx
.next:  ld      a,l
        and     0Fh
        JRF      nz,.man
        res     5,l
        exx
        ret
.down:  ex      de,hl
        dec     l
        ld      (hl),86h
        dec     l
        ld      (hl),a
        dec     l
        ld      (hl),2Eh
        ex      de,hl
        exx
        jr      .next
        ENDM
        MACRO   X48R0
        IF N48M
        ASSERT  LOW PLIST = 0 && LOW RUNS = 0
        ELSE
; NREFR: the sums of place A from the board on BRD
NREFR:  call    PLACE
        ld      h,d
        ld      l,e
        ld      b,16
.z:     ld      (hl),0
        inc     l
        djnz    .z
        IF N48X
        ld      h,XPG
        ld      (hl),b                  ; Black's
        inc     l
        ld      (hl),b
        ld      a,l
        sub     9
        ld      l,a
        ld      (hl),b                  ; White's
        inc     l
        ld      (hl),b
        ENDIF
        ld      hl,NSTRT                ; the empty board's sums, for both views
        push    hl
        push    hl
        exx
        ld      de,BRD
        exx
.man:   ld      b,d
        ld      c,e
        pop     hl
        call    ADDTO
        pop     hl
        call    ADDTO
        ld      a,e                     ; DE = the place again
        sub     16
        ld      e,a
        exx
.sq:    ld      a,e
        or      a
        jp      m,.end
        ld      a,(de)
        inc     e
        and     0Fh
        jr      z,.sq                   ; (the bytes off the board are 80h)
        ld      c,a
        ld      b,HIGH MANT
        ld      l,e
        dec     l
        ld      h,HIGH SQL
        ld      ixl,e
        set     7,l                     ; Black's view first: the stack gives White's back first
        set     5,c
        ld      a,(bc)
        add     a,(hl)
        ld      e,a
        set     4,c
        ld      a,(bc)
        ld      d,a
        push    de
        res     7,l
        res     5,c
        ld      a,(bc)
        ld      d,a
        res     4,c
        ld      a,(bc)
        add     a,(hl)
        ld      e,a
        push    de
        ld      d,HIGH BRD
        ld      e,ixl
        exx
        jr      .man
.end:   exx
        ret
        ENDIF
        IF N48X && !N48Z
; TAKE and ADDTO for sums 8 and 9; ADDTO leaves DE and BC 8 on
TAKE2:  NEXTP   7
        ld      b,XPG
        ld      d,b
        ld      a,(de)
        sub     (hl)
        ld      (bc),a
        inc     e
        inc     c
        NEXTP   8
        ld      a,(de)
        sub     (hl)
        ld      (bc),a
        IF N48Y
XK = 9
        REPT    2
        inc     e
        inc     c
        NEXTP   XK
        ld      a,(de)
        sub     (hl)
        ld      (bc),a
XK = XK + 1
        ENDR
        ENDIF
        ex      af,af'
        ld      de,TEMP
        ret
        ENDIF
        ENDM
        MACRO   X48Q
        IF N48X && !N48Z
ADD2:   push    bc
        push    de
        NEXTP   7
        ld      b,XPG
        ld      d,b
        ld      a,(de)
        add     a,(hl)
        ld      (bc),a
        inc     e
        inc     c
        NEXTP   8
        ld      a,(de)
        add     a,(hl)
        ld      (bc),a
        IF N48Y
XK = 9
        REPT    2
        inc     e
        inc     c
        NEXTP   XK
        ld      a,(de)
        add     a,(hl)
        ld      (bc),a
XK = XK + 1
        ENDR
        ENDIF
        pop     de
        pop     bc
        ret
        ENDIF
        ENDM

        IF N48M
        MACRO   X48HID                  ; (FNQM) seldom run, in the hidden rows of the screen: the start copies it there (ovl.asm)
ODD:    add     a,a
        jp      c,EPROWS
        jp      m,WCASTL
        rrca                            ; a promotion
        ld      c,a
        xor     7
        jr      z,.q
        ld      a,3
.q:     add     a,2
        ld      l,a
        ld      a,(ix + 7)
        add     a,0FFh
        ld      a,l
        adc     a,0
        ld      (de),a
        set     2,e
        ld      a,(ix + RF + 3)
        and     8
        or      c
        ld      c,a
        ld      l,(ix + RF + 1)
        call    COMES
        ld      c,(ix + RF + 3)
        ld      l,(ix + RF)
        res     7,l
        call    COMES
        ld      a,(ix + 7)
        ld      c,a
        or      a
        jp      nz,WLAST
        ret
        ENDM
        MACRO   X48HID2
NMSET:  push    af                      ; the rest of NMASK: the masks into the code
        ld      a,c
        ld      (NMCW + 1),a
        ld      (NMLW + 1),a
        ld      (QMCW + 1),a
        ld      (QMLW + 1),a
        ld      a,(PLIST + 16)
        and     4
        ld      (NMCB + 1),a
        ld      (NMLB + 1),a
        ld      (QMCB + 1),a
        ld      (QMLB + 1),a
        pop     af
        ret
        ENDM
        MACRO   X48N
; NMASK: A = the masks the kings ask for, and they stand in the code. Clobbers C.
NMASK:  ld      a,(PLIST)
        and     4
        ld      c,a
        ld      a,(PLIST + 16)
        and     4
        add     a,a
        or      c
NMASKN: cp      0FFh
        ret     z
        ld      (NMASKN + 1),a
        IF FNQM
        IF FNWH
        jp      NMSETW
        ELSE
        jp      NMSET
        ENDIF
EPROWS: ld      a,3
        call    MOVER
        ld      a,c                     ; (the mover's code + 20h) the pawn taken: behind the square
        xor     28h
        ld      c,a
        ld      a,(ix + RF + 1)
        res     3,a                     ; (the engine's mark)
        xor     10h
        ld      l,a
        jp      COMES
        ELSE
        push    af
        ld      a,c
        ld      (NMCW + 1),a
        ld      (NMLW + 1),a
        ld      a,(PLIST + 16)
        and     4
        ld      (NMCB + 1),a
        ld      (NMLB + 1),a
        pop     af
        ret
        ENDIF
        ENDM
        ENDIF

        MACRO   X48S
; NINIT: the squares' table, at the start of every THINK (the place is the FEN's between moves)
NINIT:  ld      hl,SQL
.s:     ld      a,l
        bit     7,a
        jr      z,.w
        xor     70h                     ; from 80h on upside down
.w:     ld      b,a
        and     70h
        rrca
        ld      c,a
        ld      a,b
        and     7
        IF N48M
        cp      4
        jr      c,.f
        xor     3
.f:
        ENDIF
        or      c
        ld      (hl),a
        inc     l
        jr      nz,.s
        ret
        ENDM
        MACRO   X48M
; by Xaver's piece codes: 1 P, 2 N, 3 K, 5 B, 6 R, 7 Q, + 8 for Black: L and H of a man's rows in White's view, L and H in Black's
MANT:   db      0,80h,0,0C0h,0,40h,80h,0, 0,0C0h,0,0C0h,0,40h,80h,40h
        db      0,WIN + 3,WIN + 1,WIN + 1,0,WIN + 1,WIN + 1,WIN + 3, 0,WIN + 3,WIN + 2,WIN + 2,0,WIN + 2,WIN + 2,WIN + 3
        db      0,0C0h,0,0C0h,0,40h,80h,40h, 0,80h,0,0C0h,0,40h,80h,0
        db      0,WIN + 3,WIN + 2,WIN + 2,0,WIN + 2,WIN + 2,WIN + 3, 0,WIN + 3,WIN + 1,WIN + 1,0,WIN + 1,WIN + 1,WIN + 3
        ASSERT  LOW MANT = 0
        ENDM
        ENDMODULE

; Where the pieces lie: MOVED, TAKE, ADDR in page B400h and VIEW in BC00h (ovl.asm), the tables and the rest in KPST's page B800h, the value in the window.
        MACRO   N48WIN
        MODULE  NX
        X48A
        X48W
        ENDMODULE
        ENDM
        MACRO   N48COLD                 ; (N48Z) what the other pages have no room for
        MODULE  NX
        X48T
        ENDMODULE
        NSAMEB                          ; (netev.asm)
        ENDM
        MACRO   N48PAGE
        ORG     PSTPG2
        MODULE  NX
        X48M
        X48R
        X48R0
        IF !N48Y
        X48Q
        ENDIF
        IF !N48Y
        X48S
        ENDIF
        IF N48Z
        X48O
        ENDIF
        ENDMODULE
        IF FKBN && N48Y
        KBNB1
        ENDIF
        IF FTUN
        FUTXB                           ; (search.asm)
        ENDIF
        DISPLAY "N48 B800h: ", /D, $ - PSTPG2, " of 256 bytes"
        ASSERT  $ <= PSTPG2 + 100h
        ENDM
;------------------------------------------------------------------------------
; RECMV (N48Z) - play the game's move in the program's record; the engine keeps none of its own (vars.asm GAME)
;
;   A ply is 3 bytes: from, to, each AND 77h, and bits 0-2 the promotion, 3-5 the man's type, 6 castling. A double step and an en passant capture
;   follow from the squares. RECPP plies lie in a page from byte RECL on.
;   In:  HL = the record, the position before the move. Out: HL = the next ply's. Clobbers AF, BC, DE, the first move of the move stack.
;------------------------------------------------------------------------------
RECPP   EQU     74
RECL    EQU     LOW GAME
        MACRO   RECMVB
RECMV:  ld      a,(hl)
        and     77h
        ld      b,a
        inc     l
        ld      a,(hl)
        and     77h
        ld      c,a
        inc     l
        ld      a,(hl)
        inc     l
        push    hl
        ld      e,a
        and     47h
        ld      d,a                     ; D = the flag, as the generator would have it
        ld      a,e
        and     38h
        cp      08h
        jr      nz,.play                ; no pawn
        ld      a,b
        xor     c
        cp      20h
        jr      z,.flag                 ; a double step
        and     7
        jr      z,.play
        ld      h,BRDH
        ld      l,c
        ld      a,(hl)
        or      a
        jr      nz,.play
        ld      a,80h                   ; another file and nobody there: en passant
.flag:  ld      d,a
.play:  ld      hl,MVSTK
        ld      (hl),b
        inc     l
        ld      (hl),c
        inc     l
        ld      (hl),d
        ld      l,LOW MVSTK
        call    MAKEC
        ld      hl,UNDO0
        ld      (UNDOP),hl
        pop     hl
        ld      a,l
        cp      RECL + 3 * RECPP
        ret     c
        ld      l,RECL
        inc     h
        ret
        ENDM
; N48M: code behind the sums, up to the game's keys. It travels in the chunks of the start code (OVLCP copies it).
        IF N48M
N48F    EQU     NX.XSTAT
        IF N48Z
N48FAT  EQU     N48F                    ; (in place)
        ELSE
N48FAT  EQU     N48B
        ENDIF
        IF N48Y
N48I    EQU     NX.SUMS + (NX.NSLOTS << 4) ; between the levels' sums and LASTR
N48IAT  EQU     N48B + 400h
N48F2AT EQU     N48B + 420h
        ENDIF
; for the program's texts (zx/calcsim-chess-zx/src/main.asm): behind the start code, until the first move is made; and until ENG_INIT, which clears there
N48GAP  EQU     N48B + 790h             ; (the tape's build looks whether nothing lies there)
N48GAPE EQU     N48B + 800h
N48GAP2 EQU     N48GAPE
        MACRO   N48FREE
        ORG     N48FAT
        DISP    N48F
        MODULE  NX
        X48N
        X48I
        ENDMODULE
        IF FTUN
        MARGINB                         ; (netev.asm)
        ENDIF
N48FE:  ENT
        ASSERT  N48Z || N48FE - N48F <= 80h
        IF N48Y
        ORG     N48F2AT
        DISP    N48FE
        IF FKBN
        KBNB2                           ; (netev.asm)
        ENDIF
N48F2E: ENT
        ASSERT  N48F2E - N48FE <= 60h
        DISPLAY "N48 behind the sums: ", /D, N48F2E - N48F, " of ", /D, ZGK - N48F, " bytes"
        ASSERT  N48F2E <= ZGK
        ORG     N48IAT
        DISP    N48I
        IF FKBN
        KBNB3
        ENDIF
N48IE:  ENT
        ASSERT  N48IE <= NX.LASTR
; in place from the tape on: behind the table's last plane, and behind the levels' sums in page 68h
        ORG     5E80h
        MODULE  NX
        X48S
        ENDMODULE
N48G:   ASSERT  N48G <= 5F00h
        IF FLATE
        ORG     7000h                   ; in the program's room, only to count its clocks: no program loads it
        LATEB
        SAVEBIN "../build/core.lat", 7000h, 100h
        ENDIF
        ORG     (NX.XPG << 8) + (NX.NSLOTS << 4) + 4    ; (Black's sums from 8 on of the last place end there)
N48J:
        IF FSTL
        LONEB
        ENDIF
N48JE:  DISPLAY "N48 5E80h: ", /D, N48G - 5E80h, " of 128, 68C4h: ", /D, N48JE - N48J, " of 60 bytes"
        ASSERT  N48JE <= 6900h
        ELSE
        DISPLAY "N48 behind the sums: ", /D, N48FE - N48F, " of ", /D, ZGK - N48F, " bytes"
        ASSERT  N48FE <= ZGK
; 10 sums: three pages before the move stack, which keeps 448 entries, for code that runs where the tape puts it, and the program's texts behind it
N48ROOM EQU     MVSTK - 300h + 100h * N48Z
        ORG     N48ROOM
        IF FKBN
        KBNB1                           ; (netev.asm)
        KBNB2
        KBNB3
        ENDIF
        IF FSTL
        LONEB
        ENDIF
        IF FKPR
        KPKB1
        KPKB2
        KPKB3
        IF !FTUN
        KDIST1
        KDIST2
        KDIST3
        ENDIF
        ENDIF
        IF N48Z
        MODULE  NX
        X48L
        ENDMODULE
        RECMVB
        ENDIF
        IF FLATE
        LATEB                           ; (ask.asm)
        ENDIF
        IF FTUN
        RAZORB                          ; (search.asm)
        ENDIF
N48RE:  DISPLAY "N48 before the move stack: ", /D, N48RE - N48ROOM, " of 768 bytes"
        ASSERT  N48RE <= MVSTK
        ENDIF
        ENDM
        ENDIF
