;==============================================================================
; strip.asm - the 128K's analysis strip (rows 17-23) and its tone
;
; What it shows. The 48K keeps its variables and the game record in the screen
; rows 17-23 and colours them blue on blue; the 128K has the RAM to keep them
; elsewhere (main.asm: 5B00h, bank 7), so the seven rows show the engine's view
; of the position while it thinks, after every completed iteration (CBTHINK):
;   row 18  an evaluation bar, White's share in white, and the score in pawns
;           from White's side ("+0.35"; "#3" White mates in 3, "#-3" Black does)
;   row 20  the depth, the nodes searched and the time taken so far
;   rows 21-22  the principal variation, up to eight plies ("e2e4 e7e5 g1f3")
; The bar maps a score s (centipawns, White's view) to White's share of the
; bar's 176 pixels as 88 + 88 s / (|s| + 200): even at 0, three quarters at
; +2 pawns, 0.9 at +8; a mate fills it. The map is monotone and saturating, so
; small differences near equality stay visible; its constant 200 is a choice
; of presentation, not a measurement.
;
; Where it runs. STRIP runs inside the search, as the engine's iteration
; callback, on the engine's stack (its contract: callback and IRQ together at
; most 256 bytes; STRIP's deepest path is about 40), with bank 0 at C000h and
; interrupts on. It uses AF, BC, DE, HL and IX (the callback's IX, the result
; block); no alternate register: the search keeps state there.
;==============================================================================

BARROW    EQU 18                ; the evaluation bar: row 18, columns 1-22 (176 pixels)
BARCOL    EQU 1
BARN      EQU 22
BARHALF   EQU BARN * 4          ; 88: the even position's share
SCCOL     EQU 23                ; the score: right-aligned in columns 23-30
INFROW    EQU 20                ; depth, nodes, time
PVROW     EQU 21                ; the PV: rows 21 and 22, five plies a row
PVPERROW  EQU 5
        IF NET48 || NET3                        ; the engine built with FMFAR 1
MATE0     EQU 20000             ; a mate's score less its plies, and the least that is one (the engine's MATEL and MATING)
MATEFR    EQU 18945
        ELSE
MATE0     EQU 7000
MATEFR    EQU 6000
        ENDIF

;------------------------------------------------------------------------------
; STRIPCLR - the strip empty: rows 17-23 white on blue, no bar (until a search's first drawing), no text.
; Clobbers AF, BC, DE, HL.
;------------------------------------------------------------------------------
STRIPCLR:
        ld      hl,HIDDEN + 20h         ; rows 17-23: bytes 20h-FFh of the pages 50h-57h
.c1:    ld      (hl),0
        inc     l
        jr      nz,.c1
        ld      l,20h
        inc     h
        ld      a,h
        cp      HIGH HIDDEN + 8
        jr      c,.c1
        ld      hl,5A00h + 32 * (VISROWS - 16)
        ld      de,5A00h + 32 * (VISROWS - 16) + 1
        ld      bc,32 * (24 - VISROWS) - 1
        ld      (hl),C_STRIP
        ldir
        ret

;------------------------------------------------------------------------------
; STRIP - the strip from the result block at IX (see the head of this file).
; Clobbers AF, BC, DE, HL.
;------------------------------------------------------------------------------
STRIP:  ld      l,(ix + R_SCORE)        ; the root's score, the side to move's view, biased by 8000h
        ld      a,(ix + R_SCORE + 1)
        xor     80h
        ld      h,a                     ; HL = s, signed
        ld      a,(USTM)                ; Black to move: White's view is -s
        or      a
        call    nz,NEGHL
        push    hl
        ld      bc,BARROW * 256 + BARCOL
        ld      d,BARN
        ld      e,C_BAR
        call    ATTR
        pop     hl
        push    hl
        call    BARW
        call    DRAWBAR
        pop     hl
        ld      de,STBUF                ; the score, right-aligned in 8 columns
        call    SCTXT
        ld      hl,STBUF + 8            ; DE = the text's end: moved to end at STBUF + 8, spaces before it
        xor     a
        ld      (hl),a
.s1:    dec     de
        dec     hl
        ld      a,e
        cp      LOW (STBUF - 1)         ; (STBUF does not cross a page: asserted below)
        jr      z,.s2
        ld      a,(de)
        ld      (hl),a
        jr      .s1
.s2:    ld      a,l                     ; the rest of the front blank
        cp      LOW STBUF
        jr      c,.s3
        ld      (hl),' '
        dec     hl
        jr      .s2
.s3:    ld      bc,BARROW * 256 + SCCOL
        ld      hl,STBUF
        call    STRLINE
        ; the line below: "depth 9  nodes 4123  15.2 s", or the book's or the only move's word
        ld      de,STBUF
        ld      a,(ix + R_KIND)
        or      a
        jr      z,.k0
        ld      hl,T_SBOOK
        dec     a
        jr      z,.k1
        ld      hl,T_SONLY
.k1:    call    STRCPY
        jr      .k2
.k0:    ld      hl,T_SDEPTH
        call    STRCPY
        ld      l,(ix + R_DEPTH)
        ld      h,0
        call    LDT32
        call    NUMT32
        ld      hl,T_SNODES
        call    STRCPY
        push    de
        push    ix
        pop     hl
        ld      de,R_NODES
        add     hl,de
        ld      de,T32
        ld      bc,4
        ldir
        pop     de
        call    NUMT32
        ld      a,' '
        ld      (de),a
        inc     de
        ld      (de),a
        inc     de
        ld      l,(ix + R_TICKS)        ; ticks (1/50 s) x 2 = tenths x 10 + a remainder
        ld      h,(ix + R_TICKS + 1)
        add     hl,hl
        call    LDT32
        jr      nc,.k3
        ld      a,1                     ; (bit 16)
        ld      (T32 + 2),a
.k3:    push    de
        call    DIV10                   ; T32 = tenths
        call    DIV10                   ; T32 = seconds, A = the tenth
        pop     de
        push    af
        call    NUMT32
        ld      a,'.'
        ld      (de),a
        inc     de
        pop     af
        add     a,'0'
        ld      (de),a
        inc     de
        ld      hl,T_SSEC
        call    STRCPY
.k2:    xor     a
        ld      (de),a
        ld      (STBUF + 30),a          ; (never past column 30)
        ld      bc,INFROW * 256 + BARCOL
        ld      hl,STBUF
        call    STRLINE
        ; the PV: two rows of at most five plies
        push    ix
        pop     hl
        ld      de,R_PV
        add     hl,de                   ; HL = the first ply (from, to, flag)
        ld      b,(ix + R_PVN)
        ld      c,PVROW
.p1:    push    bc
        ld      de,STBUF
        ld      c,PVPERROW
.p2:    ld      a,b
        or      a
        jr      z,.p3
        push    bc
        call    PLYTXT                  ; HL + 3
        pop     bc
        dec     b
        dec     c
        jr      nz,.p2
.p3:    xor     a
        ld      (de),a
        ld      a,b                     ; B = the plies left
        pop     bc
        ld      b,a
        push    hl
        push    bc
        ld      b,c
        ld      c,BARCOL
        ld      hl,STBUF
        call    STRLINE
        pop     bc
        pop     hl
        inc     c
        ld      a,c
        cp      PVROW + 2
        jr      c,.p1
        ret
        ASSERT  HIGH STBUF = HIGH (STBUF + 33), "STRIP's right-alignment assumes STBUF in one page"
        ASSERT  LOW STBUF != 0

; STRIPCB: STRIP from the iteration callback, at most every half second (STRGAP ticks): the first iterations end
; within a few frames of each other, and a drawing costs about 30 ms (measured with the hint's search: 4.03 s
; for 1,024 nodes with four drawings, 3.91 s with none). Clobbers AF, BC, DE, HL.
STRGAP    EQU 25
STRIPCB:
        ld      l,(ix + R_TICKS)
        ld      h,(ix + R_TICKS + 1)
        ld      de,(STLAST)
        or      a
        sbc     hl,de
        ld      de,STRGAP
        sbc     hl,de
        ret     c
        ld      l,(ix + R_TICKS)
        ld      h,(ix + R_TICKS + 1)
        ld      (STLAST),hl
        jp      STRIP

; STRIPHL: STRIP from the result block at HL (ENG_THINK's return), from the main loop; the next search's
; callback starts its half-second count from 0. Keeps HL and IX.
STRIPHL:
        push    hl
        push    hl
        ld      hl,0
        ld      (STLAST),hl
        pop     hl
        push    ix
        push    hl
        pop     ix
        call    STRIP
        pop     ix
        pop     hl
        ret

; PLYTXT: HL = a ply (from, to, flag; 0x88) -> "e7e8q " at DE. HL + 3. Clobbers AF, BC.
PLYTXT: ld      a,(hl)
        call    SQ64
        call    SQTXT
        inc     hl
        ld      a,(hl)
        call    SQ64
        call    SQTXT
        inc     hl
        ld      a,(hl)                  ; bits 0-2: the promotion's piece type (ENG_LEGAL's flag)
        inc     hl
        and     7
        jr      z,.p1
        push    hl
        ld      hl,T_FENB               ; " pnk-brq"
        call    ADDA
        ld      a,(hl)
        pop     hl
        ld      (de),a
        inc     de
.p1:    ld      a,' '
        ld      (de),a
        inc     de
        ret

; SCTXT: HL = a score (centipawns, White's view, signed) -> "+0.35", "-1.20", "0.00", "#3", "#-3" at DE (no 0).
; DE after the text. Clobbers AF, BC, HL.
SCTXT:  ld      c,'+'                   ; C = the sign
        bit     7,h
        jr      z,.t1
        call    NEGHL
        ld      c,'-'
.t1:    push    de                      ; |s| >= MATEFR: a mate, MATE0 - |s| plies away
        ld      de,MATEFR
        or      a
        sbc     hl,de
        push    af
        add     hl,de
        pop     af
        pop     de
        jr      nc,.mate
        ld      a,h
        or      l
        jr      nz,.t2
        ld      c,' '                   ; (0.00 unsigned)
.t2:    ld      a,c
        cp      ' '
        jr      z,.t3
        ld      (de),a
        inc     de
.t3:    ld      bc,100                  ; pawns, then the hundredths in two digits
        xor     a
.t4:    or      a
        sbc     hl,bc
        jr      c,.t5
        inc     a
        jr      .t4
.t5:    add     hl,bc
        push    hl
        ld      l,a
        ld      h,0
        call    LDT32
        call    NUMT32
        ld      a,'.'
        ld      (de),a
        inc     de
        pop     hl
        ld      a,l
        ld      b,'0' - 1
.t6:    inc     b
        sub     10
        jr      nc,.t6
        add     a,'0' + 10
        ld      c,a
        ld      a,b
        ld      (de),a
        inc     de
        ld      a,c
        ld      (de),a
        inc     de
        ret
.mate:  push    bc                      ; C = the sign
        ld      a,'#'
        ld      (de),a
        inc     de
        ld      a,c
        cp      '-'
        jr      nz,.m1
        ld      (de),a
        inc     de
.m1:    ex      de,hl                   ; moves = (MATE0 - |s| + 1) / 2
        push    hl
        ld      hl,MATE0 + 1
        or      a
        sbc     hl,de
        srl     h
        rr      l
        call    LDT32
        pop     de
        call    NUMT32
        pop     bc
        ret

; BARW: HL = s (centipawns, White's view, signed) -> A = White's share of the bar in pixels,
; 88 + 88 s / (|s| + 200), computed as 88 +- (88 - 17600 / (|s| + 200)); a mate (|s| >= MATEFR) fills it.
; Clobbers AF, BC, DE, HL.
BARW:   ld      a,h
        or      a
        push    af                      ; the sign (S)
        call    m,NEGHL
        ld      de,-MATEFR
        add     hl,de
        ld      a,BARHALF
        jr      c,.b3                   ; a mate: q = 88
        ld      de,MATEFR + 200
        add     hl,de                   ; HL = |s| + 200
        ex      de,hl
        ld      hl,BARHALF * 200
        ld      a,BARHALF               ; A = 88 - the quotient (which is 0 to 88: |s| + 200 is 200 to 19144)
.b1:    or      a
        sbc     hl,de
        jr      c,.b3
        dec     a
        jr      .b1
.b3:    ld      c,a                     ; C = q
        pop     af
        ld      a,BARHALF
        jp      m,.b4
        add     a,c
        ret
.b4:    sub     c
        ret
        ASSERT  BARHALF * 200 < 65536

; DRAWBAR: A = White's share in pixels (0-176) -> row 18's bar: whole cells white, one cell part white, the rest
; black, and a notch at the middle (pixel lines 0 and 7). Clobbers AF, BC, DE, HL.
DRAWBAR:
        ld      c,a
        and     7
        ld      hl,PMASK
        call    ADDA
        ld      e,(hl)                  ; E = the part cell's byte
        ld      a,c
        rrca
        rrca
        rrca
        and     1Fh
        ld      d,a                     ; D = the whole cells
        ld      bc,BARROW * 256 + BARCOL
        call    SCRAD
        ld      b,8
.l1:    push    hl
        push    bc
        ld      c,0
.c1:    ld      a,c
        cp      d
        ld      a,0FFh
        jr      c,.c2
        ld      a,e
        jr      z,.c2
        xor     a
.c2:    ld      (hl),a
        inc     l
        inc     c
        ld      a,c
        cp      BARN
        jr      c,.c1
        pop     bc
        pop     hl
        ld      a,b
        cp      8
        jr      z,.n1
        cp      1
        jr      nz,.n2
.n1:    push    hl                      ; the notch: the two pixels either side of the middle inverted
        ld      a,l
        add     a,BARN / 2 - 1
        ld      l,a
        ld      a,(hl)
        xor     01h
        ld      (hl),a
        inc     l
        ld      a,(hl)
        xor     80h
        ld      (hl),a
        pop     hl
.n2:    inc     h
        djnz    .l1
        ret
PMASK:  DB      00h, 80h, 0C0h, 0E0h, 0F0h, 0F8h, 0FCh, 0FEh

; NEGHL: HL = -HL. Clobbers AF.
NEGHL:  xor     a
        sub     l
        ld      l,a
        sbc     a,a
        sub     h
        ld      h,a
        ret

; LDT32: T32 = HL (the high word 0). Keeps every register and the flags.
LDT32:  ld      (T32),hl
        push    hl
        ld      hl,0
        ld      (T32 + 2),hl
        pop     hl
        ret

; STRLINE: row B, columns C-30 cleared, then the text at HL from column C (at most 31 - C characters; the strip's
; colours stay as STRIPCLR set them). Clobbers AF, DE, HL; BC kept.
STRLINE:
        push    hl
        push    bc
        call    SCRAD
        ld      a,31
        sub     c
        ld      e,a                     ; E = the cells
        ld      d,8
.l1:    push    hl
        ld      b,e
        xor     a
.c1:    ld      (hl),a
        inc     l
        djnz    .c1
        pop     hl
        inc     h
        dec     d
        jr      nz,.l1
        pop     bc
        pop     hl
        jp      PRAT

; DIV10: T32 = T32 / 10, A = the remainder. Clobbers B, HL.
DIV10:  xor     a
        ld      b,32
.d1:    ld      hl,T32                  ; T32 one bit left into A
        sla     (hl)
        inc     hl
        rl      (hl)
        inc     hl
        rl      (hl)
        inc     hl
        rl      (hl)
        rla
        cp      10
        jr      c,.d2
        sub     10
        ld      hl,T32
        inc     (hl)                    ; (bit 0 was shifted in as 0)
.d2:    djnz    .d1
        ret

; NUMT32: T32 (consumed) in decimal at DE, no leading zero ("0" for 0): each power of ten from 10^9 down
; subtracted while it goes (a digit costs at most ten 32-bit subtractions, about a tenth of DIV10's shifts).
; Clobbers AF, BC, HL.
NUMT32: ld      hl,P10TAB
        ld      c,0                     ; C = 1 once a digit is written
.n1:    ld      b,'0' - 1
.n2:    inc     b
        call    SUB32
        jr      nc,.n2
        call    ADD32                   ; one too many: back
        ld      a,b
        cp      '0'
        jr      nz,.n3
        ld      a,c
        or      a
        jr      z,.n4                   ; a leading zero
        ld      a,b
.n3:    ld      (de),a
        inc     de
        ld      c,1
.n4:    inc     hl
        inc     hl
        inc     hl
        inc     hl
        ld      a,l
        cp      LOW P10END
        jr      nz,.n1
        ld      a,c
        or      a
        ret     nz
        ld      a,'0'                   ; the value 0
        ld      (de),a
        inc     de
        ret
P10TAB: DD      1000000000, 100000000, 10000000, 1000000, 100000, 10000, 1000, 100, 10, 1
P10END:

; SUB32: T32 -= the 32-bit value at HL; CY: it went below 0. Keeps BC, DE, HL.
SUB32:  push    de
        push    hl
        ld      de,T32
        ld      a,(de)
        sub     (hl)
        ld      (de),a
        REPT    3
        inc     de
        inc     hl
        ld      a,(de)
        sbc     a,(hl)
        ld      (de),a
        ENDR
        pop     hl
        pop     de
        ret
; ADD32: T32 += the 32-bit value at HL. Keeps BC, DE, HL.
ADD32:  push    de
        push    hl
        ld      de,T32
        ld      a,(de)
        add     a,(hl)
        ld      (de),a
        REPT    3
        inc     de
        inc     hl
        ld      a,(de)
        adc     a,(hl)
        ld      (de),a
        ENDR
        pop     hl
        pop     de
        ret

;------------------------------------------------------------------------------
; BEEP - a short tone on the AY's channel A (about 1 kHz: 1.7734 MHz / 16 / 111),
; from volume 13 down one step a frame (the IRQ). Clobbers AF, BC, E.
;------------------------------------------------------------------------------
BEEP:   di
        xor     a
        ld      e,111
        call    AYW
        ld      a,1
        ld      e,0
        call    AYW
        ld      a,8
        ld      e,13
        call    AYW
        ld      a,13
        ld      (SNDV),a
        ei
        ret
