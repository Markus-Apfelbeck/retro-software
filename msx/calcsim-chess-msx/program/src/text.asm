;==============================================================================
; text.asm - proportional text in SCREEN 7: the Latin font, kana and kanji
;
; Purpose. Strings in English, German and Japanese, drawn in boxes, measured,
; centred; decimal numbers. A line of text is drawn in two steps:
;   1. the glyphs are ORed into TB, a 1-bit-per-pixel box (TBS bytes per row,
;      up to 16 rows), at any pixel position (proportional spacing);
;   2. TSHOW sends the box to VRAM with one HMMC command, two pixels per byte,
;      each bit pair turned into a byte of the box's two colours (PAIR).
;
; The glyphs. Latin glyphs come from the program's own font (tools/font.py:
; 115 glyphs in an 11-row cell, widths 1-7 art columns). SCREEN 7's pixels
; are half as wide as tall, so every art column is drawn two pixels wide
; (DBLN): 2-pixel stems and 1-pixel horizontal strokes give an even, bold
; line on a television. Full-width characters (byte 1Fh, then the character
; number as two 6-bit halves) are read from the machine's own Kanji ROM
; through ports D8h/D9h at the moment they are drawn [1]; the disk holds
; character numbers, never font data. They are widened from 16 to 24 pixels:
; each source column pair (a, b) becomes (a, a OR b, b) (SC15), so the glyph
; looks 12 x 16 and every dot stays two pixels wide. Without a Kanji ROM the
; Japanese text uses the program's own half-width katakana (tools/kana.py),
; read from VRAM one character at a time (KFIDX).
;
; Speed, measured on 11 Dec 2026 in frames (the NMS 8245 at 50 Hz in English;
; the FS-A1ST at 60 Hz in Japanese with kanji), move list / help page:
;   before                                              23 / 129   29 / 172
;   TSHOW: only the text's part by HMMC, the rest HMMV  22 / 112   27 / 137
;   the HMMC stream inline (about 75 T a byte, was 130) 17 /  92   21 / 105
;   TGLYPH: a row is two DBLN look-ups and one 24-bit
;   shift, no calls                                     13 /  69   17 /  98
;   TKANJI skips blank glyph rows                       13 /  69   17 /  95
; Every screenshot stayed pixel-identical. What is left on the Japanese help
; page is about half rendering (the Kanji ROM, the widening) and half the
; HMMC stream.
;
; [1] ASCII Corporation, MSX2 Technical Handbook (Tokyo: ASCII, 1987),
;     Appendix 6 (the I/O map: Kanji ROM ports D8h-DBh); the character
;     numbers were measured on the FS-A1ST's and FS-A1GT's ROMs (10 Dec 2026).
;==============================================================================

;------------------------------------------------------------------------------
; TBOX: start a box: HL = width (pixels, even), A = height (rows), D = ink,
; E = paper. Latin glyphs sit 3 rows down in a 16-row box, else on row 0.
;   Clobbers: AF, BC, DE, HL.
;------------------------------------------------------------------------------
TBOX:   ld      (TW),hl
        ld      (TH),a
        ld      b,0
        cp      16                      ; 16-row boxes (kanji) lift the 11-row Latin cell by 3
        jr      nz,.o
        ld      b,3                     ; rows, so mixed lines share one baseline
.o:     ld      a,b
        ld      (TLOFF),a
        ld      a,d
        ld      (TFG),a
        ld      a,e
        ld      (TBG),a
        ld      hl,0
        ld      (TX),hl
        ld      hl,(TW)                 ; clear the rows in use, as wide as the box
        srl     h                       ; (+ 4 bytes: a glyph ORs up to 4 bytes past its pen)
        rr      l
        srl     h
        rr      l
        srl     l
        ld      a,l
        add     a,5
        cp      TBS
        jr      c,.w
        ld      a,TBS
.w:     ld      (TBCW),a
        ld      hl,TB
        ld      a,(TH)
        ld      c,a
.c:     ld      a,(TBCW)                ; TBS bytes a row; only the box's own width is cleared
        ld      b,a
        xor     a
        push    hl
.c1:    ld      (hl),a
        inc     hl
        djnz    .c1
        pop     hl
        ld      de,TBS
        add     hl,de
        dec     c
        jr      nz,.c
        ret
TBCW:   DB      0

; TPAD: advance the pen by A pixels. TSETX: pen to HL.
;   Clobbers: AF, HL.
TPAD:   ld      hl,(TX)
        add     a,l
        ld      l,a
        jr      nc,TSETX
        inc     h
; TSETX: the pen to x = HL.
TSETX:  ld      (TX),hl
        ret

;------------------------------------------------------------------------------
; TSTR: draw the string at HL (ends with 00h) at the pen. TSTRID: string id A
; in the current language.
;   Clobbers: AF, BC, DE, HL, IX.
;------------------------------------------------------------------------------
TSTRID: call    GETSTR
; TSTR: draw the string at HL (ends with 00h) at the pen; 1Fh marks a full-width
; character.
TSTR:   ld      a,(hl)
        or      a
        ret     z
        inc     hl
        cp      1Fh                     ; 1Fh: a full-width character follows (two 6-bit halves)
        jr      z,.kj
        push    hl
        call    TGLYPH
        pop     hl
        jr      TSTR
.kj:    ld      b,(hl)
        inc     hl
        ld      c,(hl)
        inc     hl
        push    hl
        call    TKANJI
        pop     hl
        jr      TSTR

; GETSTR: HL = string id A in the language LANG. The language tables live in
; VRAM (page 0 below the sprite tables, STRVRAM; STRLOAD puts them there at
; start): the string is copied to one of two RAM buffers in turn, so the last
; two strings fetched stay valid. BC, DE kept.
GETSTR: push    de
        push    bc
        ld      e,a
        ld      a,(LANG)
        add     a,a                     ; the language's pointer table: LANGTAB + 2 x LANG
        ld      l,a
        ld      h,0
        ld      bc,LANGTAB              ; (a VRAM address: DISP in main.asm)
        add     hl,bc
        call    VRWORD                  ; HL = this language's pointer table
        ld      d,0
        add     hl,de
        add     hl,de
        call    VRWORD                  ; HL = the string in VRAM
        call    VRADDR
        ld      a,(GSFLIP)              ; two buffers in turn: the caller may hold the previous
        xor     1                       ; string while it fetches the next
        ld      (GSFLIP),a
        ld      hl,GSB0
        jr      z,.g1
        ld      hl,GSB1
.g1:    push    hl
        ld      b,GSBLEN
.c:     in      a,(VDPD)                ; VRAM -> RAM through port 98h, the address auto-increments
        ld      (hl),a
        inc     hl
        or      a
        jr      z,.x
        cp      1Fh                     ; a Kanji code: its two bytes as they are (the low
        jr      nz,.n                   ; one may be 00h: む, 想, ... measured garbling the
        in      a,(VDPD)                ; rest of S_L5, S_I_LOAD, S_I_FWD, S_H5 with the
        ld      (hl),a                  ; buffer's older string)
        inc     hl
        in      a,(VDPD)
        ld      (hl),a
        inc     hl
        dec     b
        dec     b
.n:     djnz    .c
        dec     hl                      ; (never: strings.py checks the length)
        ld      (hl),0
.x:     pop     hl
        pop     bc
        pop     de
        ret

; VRWORD: HL = the word at VRAM address HL (page 0)
;   Clobbers: AF, C, HL.
VRWORD: call    VRADDR
        in      a,(VDPD)
        ld      l,a
        nop                             ; a NOP between the two reads: time for the VDP to fetch
        in      a,(VDPD)                ; the next VRAM byte at the Z80's fastest IN rate
        ld      h,a
        ret

;------------------------------------------------------------------------------
; TWIDTH: DE = the drawn width of the string at HL (pixels). HL kept.
;------------------------------------------------------------------------------
TWIDTH: push    hl
        ld      de,0
.w:     ld      a,(hl)
        or      a
        jr      z,.x
        inc     hl
        cp      1Fh
        jr      nz,.lat
        inc     hl
        inc     hl
        ld      a,24                    ; a widened kanji is 24 pixels wide
        jr      .add
.lat:   call    FIDX
        ld      a,(bc)                  ; FONTW
        add     a,a                     ; Latin: art columns x 2 (doubled) + the glyph gap
        add     a,FONT_GAP
.add:   add     a,e
        ld      e,a
        jr      nc,.w
        inc     d
        jr      .w
.x:     pop     hl
        ret

; FIDX: BC = FONTW + index of code A ('?' for codes without a glyph)
;   Clobbers: AF, BC, DE, HL.
FIDX:   cp      0A1h                    ; A1h-DFh: the own half-width kana (KFIDX)
        jr      nc,KFIDX                ; codes A1h-DFh are kana, drawn by the same renderer
        cp      FONT_FIRST
        jr      c,.q
        cp      FONT_LAST + 1
        jr      c,.ok
.q:     ld      a,'?'                   ; a code with no glyph shows as '?', never as garbage
.ok:    sub     FONT_FIRST
        ld      c,a
        ld      b,0
        push    hl
        ld      hl,FONTW
        add     hl,bc
        ld      b,h
        ld      c,l
        pop     hl
        ret

; KFIDX: a half-width kana (A1h-DFh, kana.py): its 12 bytes (width, 11 row
; bytes) from the language file's KANAF in VRAM into KGB; BC = KGB. Read as
; GETSTR reads the strings. HL, DE kept.
KFIDX:  cp      0E0h
        jr      nc,FIDX.q               ; E0h and up: no kana either
        push    hl
        push    de
        sub     0A1h
        ld      l,a
        ld      h,0
        add     hl,hl
        add     hl,hl
        ld      d,h
        ld      e,l
        add     hl,hl
        add     hl,de                   ; 12 bytes a kana: width and 11 rows
        ld      de,KANAF
        add     hl,de
        call    VRADDR
        ld      hl,KGB
        ld      b,12
.r:     in      a,(VDPD)
        ld      (hl),a
        inc     hl
        djnz    .r
        ld      bc,KGB
        pop     de
        pop     hl
        ret

;------------------------------------------------------------------------------
; TGLYPH: one glyph (code A) at the pen: the Latin font, or a kana (KGB).
;   Clobbers: AF, BC, DE, HL, IX.
;------------------------------------------------------------------------------
TGLYPH: call    FIDX                    ; BC = FONTW + i, or KGB
        ld      a,(bc)
        push    af                      ; width (art columns)
        ld      ix,KGB + 1              ; a kana: its rows follow the width
        ld      a,c
        cp      LOW KGB
        jr      nz,.lat
        ld      a,b
        cp      HIGH KGB
        jr      z,.go
.lat:   ld      hl,-FONTW               ; i = BC - FONTW
        add     hl,bc
        ld      d,h
        ld      e,l
        add     hl,hl                   ; 11 i
        ld      b,h
        ld      c,l
        add     hl,hl
        add     hl,hl
        add     hl,bc
        add     hl,de
        ld      de,FONTB
        add     hl,de
        push    hl
        pop     ix                      ; IX = the glyph's 11 row bytes
.go:    call    TROW0                   ; HL = TB row TLOFF + pen / 8, A = pen & 7
        ld      (TGSH),a                ; each row: the art byte doubled by two DBLN
        ld      b,11                    ; lookups (DBLN 16-aligned: OR, no carry), shifted
.row:   push    bc                      ; right by the pen's bits into 24 bits, ORed into
        push    hl                      ; TB (11 Dec: was 32-bit shifts and calls)
        ld      a,(ix+0)
        inc     ix
        ld      c,a
        ld      h,HIGH DBLN
        rrca
        rrca
        rrca
        rrca
        and     0Fh
        or      LOW DBLN
        ld      l,a
        ld      d,(hl)
        ld      a,c
        and     0Fh
        or      LOW DBLN
        ld      l,a
        ld      e,(hl)
        ld      c,0
        ld      a,(TGSH)
        or      a
        jr      z,.o
        ld      b,a
.sh:    srl     d
        rr      e
        rr      c
        djnz    .sh
.o:     pop     hl
        push    hl
        ld      a,(hl)
        or      d
        ld      (hl),a
        inc     hl
        ld      a,(hl)
        or      e
        ld      (hl),a
        inc     hl
        ld      a,(hl)
        or      c
        ld      (hl),a
        pop     hl
        ld      de,TBS
        add     hl,de
        pop     bc
        djnz    .row
        pop     af                      ; pen += 2 w + gap
        add     a,a
        add     a,FONT_GAP
        jp      TPAD
TGSH:   DB      0

; TROW0: HL = TB + TLOFF x TBS + pen / 8, A = pen AND 7
;   Clobbers: AF, B, DE, HL.
TROW0:  ld      a,(TLOFF)
; TROWA: as TROW0 with the line offset in A.
TROWA:  ld      hl,TB
        or      a
        jr      z,.t2
        ld      de,TBS
        ld      b,a
.t1:    add     hl,de                   ; the row: TB + TLOFF x TBS (at most 3 additions)
        djnz    .t1
.t2:    ld      de,(TX)
        ld      a,e
        and     7
        push    af
        srl     d                       ; the byte: pen / 8; A keeps the bit offset pen AND 7
        rr      e
        srl     d
        rr      e
        srl     d
        rr      e
        add     hl,de
        pop     af
        ret

; ORSH: OR the 32 bits OB..OB+3, shifted right by A, into (HL)..(HL+3)
;   Clobbers: AF, BC, DE, HL.
ORSH:   ld      b,a
        ld      a,(OB+1)
        ld      c,a
        ld      a,(OB+2)
        ld      d,a
        ld      a,(OB+3)
        ld      e,a
        ld      a,(OB)
        inc     b                       ; shift count + 1: the loop tests before it shifts
.s:     dec     b
        jr      z,.o
        srl     a
        rr      c
        rr      d
        rr      e
        jr      .s
.o:     or      (hl)
        ld      (hl),a
        inc     hl
        ld      a,c
        or      (hl)
        ld      (hl),a
        inc     hl
        ld      a,d
        or      (hl)
        ld      (hl),a
        inc     hl
        ld      a,e
        or      (hl)
        ld      (hl),a
        ret

;------------------------------------------------------------------------------
; TKANJI: the full-width character B x 64 + C from the Kanji ROM at the pen.
; Only reached with a Kanji ROM: without one the Japanese table is the kana
; one (CHESSSTK.BIN), which has no full-width codes (the hollow-box fallback
; was dropped on 11 Dec for room).
;   Clobbers: AF, BC, DE, HL.
;------------------------------------------------------------------------------
TKANJI: di                              ; the Kanji ROM's two ports must not be interleaved
        ld      a,c                     ; with another reader: interrupts off for the 32 reads
        out     (KJLO),a
        ld      a,b
        out     (KJHI),a
        ld      hl,KBUF
        ld      b,32
.rd:    in      a,(KJHI)                ; the 32 bytes come out of port D9h one after another
        ld      (hl),a
        inc     hl
        djnz    .rd
        ei
        xor     a
        call    TROWA                   ; row 0 of the box
        ld      (TGSH),a
        ld      c,0                     ; C = glyph row 0-15
.row:   push    hl
        push    bc
        ; left and right source bytes of row C
        ld      a,c
        cp      8
        jr      c,.top
        add     a,8                     ; the ROM's order: top-left, top-right, bottom-left,
.top:   ld      hl,KBUF                 ; bottom-right 8 x 8 blocks
        add     a,l
        ld      l,a
        jr      nc,.k1
        inc     h
.k1:    ld      b,(hl)                  ; B = left byte
        ld      de,8
        add     hl,de
        ld      c,(hl)                  ; C = right byte
        ld      a,b
        or      c
        jr      z,.blank                ; nothing to OR on this row
        ld      a,b
        call    SCALE                   ; DE = 12 bits of the left half
        ld      a,d
        add     a,a                     ; the 24 widened bits are packed into OB..OB+2 for ORSH
        add     a,a
        add     a,a
        add     a,a
        ld      b,a
        ld      a,e
        rrca
        rrca
        rrca
        rrca
        and     0Fh
        or      b
        ld      (OB),a                  ; bits 11-4
        ld      a,e
        add     a,a
        add     a,a
        add     a,a
        add     a,a
        ld      b,a                     ; bits 3-0 of the left half, high nibble
        ld      a,c
        call    SCALE
        ld      a,d
        or      b
        ld      (OB+1),a
        ld      a,e
        ld      (OB+2),a
        xor     a
        ld      (OB+3),a
        pop     bc
        pop     hl
        push    hl
        push    bc
        ld      a,(TGSH)
        call    ORSH
.blank: pop     bc
        pop     hl
        ld      de,TBS
        add     hl,de
        inc     c
        ld      a,c
        cp      16
        jr      nz,.row
        ld      a,24                    ; the pen moves on by the widened glyph's 24 pixels
        jp      TPAD

; SCALE: DE = SC15[A]: the byte A widened to 12 bits (D bits 11-8, E bits 7-0)
;   Clobbers: F, DE.
SCALE:  push    hl
        ld      l,a
        ld      h,0
        add     hl,hl                   ; SC15: one 16-bit word per source byte (assets.py)
        ld      de,SC15
        add     hl,de
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        pop     hl
        ret

;------------------------------------------------------------------------------
; TSHOW: send the box to VRAM at (BC, DE); BC even. NIB2 turns 4 pixels (a
; nibble of TB) into 2 bytes of the box's colours; the stream waits for TR
; before each byte (the command engine takes it when it is ready).
;   Clobbers: AF, BC, DE, HL, IX.
;------------------------------------------------------------------------------
TSHOW:
        IFDEF   NOSHOW
        ret
        ENDIF
        ld      hl,(TX)                 ; only the text's part goes through HMMC: EW =
        ld      a,l                     ; the pen's end rounded up to 8; the rest of the
        or      7                       ; box is an HMMV fill with the paper (11 Dec;
        ld      l,a                     ; the move list's empty lines, the help page)
        inc     hl
        push    de                      ; [y]
        ld      de,(TW)
        or      a
        sbc     hl,de
        jr      nc,.full                ; the text reaches the box's end
        push    bc                      ; [y, x]
        add     hl,de                   ; HL = EW
        ld      (TW),hl
        ex      de,hl                   ; DE = EW, HL = the box's width
        or      a
        sbc     hl,de
        push    hl                      ; [y, x, the rest's width]
        ex      de,hl
        add     hl,bc                   ; HL = x + EW
        pop     bc
        pop     ix
        pop     de
        push    de
        push    ix                      ; [y, x]
        ld      a,(TH)
        call    SETDST
        ld      a,(TBG)
        call    FILLC
        pop     bc
.full:  pop     de
        push    bc
        push    de
        ld      a,(TBG)                 ; P[0..3]: 00 paper paper, 01 paper ink, 10 ink paper, 11 ink ink
        ld      b,a
        add     a,a
        add     a,a
        add     a,a
        add     a,a
        ld      c,a
        ld      a,(TFG)
        ld      d,a
        add     a,a
        add     a,a
        add     a,a
        add     a,a
        ld      e,a
        ld      hl,PAIR                 ; PAIR: the four colour bytes two pixels (one TB bit pair)
        ld      a,c                     ; can become, for this box's ink and paper
        or      b
        ld      (hl),a
        inc     hl
        ld      a,c
        or      d
        ld      (hl),a
        inc     hl
        ld      a,e
        or      b
        ld      (hl),a
        inc     hl
        ld      a,e
        or      d
        ld      (hl),a
        ld      hl,NIB2                 ; NIB2[n] = P[n >> 2], P[n & 3]
        ld      c,0
.t:     ld      a,c                     ; 16 entries of 2 bytes: one TB nibble -> 2 VRAM bytes
        rrca
        rrca
        and     3
        call    .p
        ld      (hl),a
        inc     hl
        ld      a,c
        and     3
        call    .p
        ld      (hl),a
        inc     hl
        inc     c
        bit     4,c
        jr      z,.t
        pop     de
        pop     hl                      ; HL = x, DE = y
        ld      bc,(TW)
        ld      a,(TH)
        call    SETDST
        ld      a,(TB)                  ; the first byte goes with the command
        rrca
        rrca
        rrca
        and     1Eh
        or      LOW NIB2
        ld      e,a
        ld      d,HIGH NIB2
        ld      a,(de)
        ld      (CMDB+12),a
        ld      a,0F0h                  ; HMMC: the CPU feeds the command one byte at a time
        ld      (CMDB+14),a
        call    VCMD
        call    HMSET                   ; R#17 = 44 without increment: every OUT to port 9Bh is
        ld      a,(TH)                  ; the next pixel byte (R#44), no register select between
        ld      (HMROWS),a
        ld      hl,TB
        ld      (TSROW),hl
        ld      hl,(TW)                 ; bytes per row (TW / 2; 0 means 256)
        srl     h
        rr      l
        ld      b,l
        ld      a,b
        ld      (TSBPR),a
        ; row 0: the rest of TB's first byte (3 outputs), then the rest of the row
        ld      hl,TB
        ld      c,(hl)
        inc     hl
        ld      d,HIGH NIB2
        ld      a,c
        rrca
        rrca
        rrca
        and     1Eh
        or      LOW NIB2
        ld      e,a
        dec     b
        jr      z,.eor
        jr      .o2
; The stream (11 Dec, inline): C = 8 pixels of TB, DE = their pair of colour
; bytes in NIB2 (aligned, so E = LOW NIB2 OR 2 x nibble); each byte waits for
; TR (S#2 bit 7). About 75 T-states a byte on the Z80, 130 before.
.row:   ld      a,(TSBPR)
        ld      b,a
        ld      hl,(TSROW)
.byte:  ld      c,(hl)
        inc     hl
        ld      a,c
        rrca
        rrca
        rrca
        and     1Eh
        or      LOW NIB2
        ld      e,a
.o1:    in      a,(VDPC)                ; wait for TR (S#2 bit 7): the VDP is ready for a byte;
        rla                             ; port 99h reads S#2 because HMSET selected it
        jr      nc,.o1
        ld      a,(de)                  ; four VRAM bytes per TB byte: two per nibble
        out     (VDPI),a
        dec     b
        jr      z,.eor
.o2:    inc     e
.o2w:   in      a,(VDPC)
        rla
        jr      nc,.o2w
        ld      a,(de)
        out     (VDPI),a
        dec     b
        jr      z,.eor
        ld      a,c
        add     a,a
        and     1Eh
        or      LOW NIB2
        ld      e,a
.o3:    in      a,(VDPC)
        rla
        jr      nc,.o3
        ld      a,(de)
        out     (VDPI),a
        dec     b
        jr      z,.eor
        inc     e
.o4:    in      a,(VDPC)
        rla
        jr      nc,.o4
        ld      a,(de)
        out     (VDPI),a
        djnz    .byte
.eor:   call    HMREL                   ; an interrupt may come in between rows
        call    HMSET                   ; between rows the interrupt may run (HMREL lets it read
        ld      hl,(TSROW)              ; S#0); HMSET selects S#2 again
        ld      de,TBS
        add     hl,de
        ld      (TSROW),hl
        ld      d,HIGH NIB2
        ld      hl,HMROWS
        dec     (hl)
        jr      nz,.row
        jp      HMREL
; .p: A = P[A]
.p:     push    hl
        ld      hl,PAIR
        add     a,l
        ld      l,a
        jr      nc,.p1
        inc     h
.p1:    ld      a,(hl)
        pop     hl
        ret
TSROW:  DW      0
TSBPR:  DB      0

;------------------------------------------------------------------------------
; Convenience: TLINE draws string HL in a box at (BC, DE), width IX (even),
; height A, ink/paper in TINK/TPAP, the text starting TINDENT pixels in.
; TCENT does the same with the text centred in the box.
;   Clobbers: AF, BC, DE, HL, IX.
;------------------------------------------------------------------------------
TLINE:  push    bc
        push    de
        push    hl
        push    ix
        pop     hl
        push    af
        ld      a,(TINK)
        ld      d,a
        ld      a,(TPAP)
        ld      e,a
        pop     af
        call    TBOX
        ld      a,(TINDENT)
        ld      l,a
        ld      h,0
        call    TSETX
        pop     hl
        call    TSTR
        pop     de
        pop     bc
        jp      TSHOW
TCENT:  ld      (TCA),a                 ; height
        ld      (TCX),bc
        ld      (TCY),de
        ld      (TCW),ix
        ld      (TCS),hl
        call    TWIDTH                  ; DE = width
        ex      de,hl
        ld      de,8                    ; a box 8-aligned: TSHOW streams whole TB bytes
        add     hl,de
        ld      a,l
        and     0F8h
        ld      l,a
        ld      de,(TCW)
        push    hl
        or      a
        sbc     hl,de
        pop     hl
        jr      c,.c1
        ld      hl,(TCW)                ; never wider than the field
.c1:    ld      (TCB),hl
        ex      de,hl                   ; x = x0 + (field - box) / 2, even
        ld      hl,(TCW)
        or      a
        sbc     hl,de
        srl     h                       ; the free space split evenly, x kept even
        rr      l
        res     0,l
        ld      de,(TCX)
        add     hl,de
        ld      (TCX),hl
        ld      a,(TINK)
        ld      d,a
        ld      a,(TPAP)
        ld      e,a
        ld      hl,(TCB)
        ld      a,(TCA)
        call    TBOX
        ld      hl,(TCS)
        call    TSTR
        ld      bc,(TCX)
        ld      de,(TCY)
        jp      TSHOW
TCA:    DB      0
TCX:    DW      0
TCY:    DW      0
TCW:    DW      0
TCB:    DW      0
TCS:    DW      0
TINK:   DB      C_BLACK
TPAP:   DB      C_PANEL
TINDENT:
        DB      4

;------------------------------------------------------------------------------
; Numbers: DEC16 writes HL as decimal text (no leading zeros) to DE, ends with
; 00h; DE points at the 00h afterwards. DEC2 writes A (0-99) as two digits.
;   Clobbers: AF, DE, HL, IX.
;------------------------------------------------------------------------------
DEC16:  push    bc
        ld      ix,POW10
        ld      b,5                     ; digits left
        ld      c,0                     ; 1 once a digit was written
.d1:    push    de
        ld      e,(ix+0)
        ld      d,(ix+1)
        inc     ix
        inc     ix
        ld      a,'0' - 1
.d2:    inc     a
        or      a
        sbc     hl,de                   ; each digit by repeated subtraction of its power of ten:
        jr      nc,.d2                  ; at most 9 rounds a digit, no division routine needed
        add     hl,de
        pop     de
        cp      '0'
        jr      nz,.w
        dec     c
        inc     c
        jr      nz,.w                   ; zeros inside the number
        dec     b
        jr      nz,.d1                  ; a leading zero: skipped
        inc     b                       ; the last digit is always written
.w:     ld      (de),a
        inc     de
        ld      c,1
        djnz    .d1
        xor     a
        ld      (de),a
        pop     bc
        ret
POW10:  DW      10000, 1000, 100, 10, 1

; DEC2: A (0-99) as two decimal digits at DE, then a 00h; the tens by repeated
; subtraction.
DEC2:   ld      b,'0' - 1
.t:     inc     b
        sub     10                      ; tens by subtraction; the units follow
        jr      nc,.t
        add     a,'0' + 10
        ex      af,af'                  ; the units wait in A' while the tens are stored
        ld      a,b
        ld      (de),a
        inc     de
        ex      af,af'
        ld      (de),a
        inc     de
        xor     a
        ld      (de),a
        ret

; STRCPY: copy the string HL to DE (without the 00h); DE after it
;   Clobbers: AF, DE, HL.
STRCPY: ld      a,(hl)
        or      a
        ret     z
        ld      (de),a
        inc     hl
        inc     de
        jr      STRCPY
