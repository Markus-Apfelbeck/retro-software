; Glyphs: half-width characters from the machine's own character font (the BIOS's CGTABL; never
; a copy of it in this program), full-width characters from the machine's kanji ROM.
;
; The kanji ROM (TH Appendix 6): write bits 5-0 of the character's lower address to D8h, bits 5-0
; of the upper address to D9h, then read its 32 bytes from D9h. Level 2 the same at DAh/DBh.
; A character's place, measured on the turbo R's font and matching the digits, Latin letters,
; kana and kanji of JIS X 0208 (CSTERM hypothesis CS-K1):
;   level 1, rows 21h-2Fh:  (j1 - 20h) x 96 + (j2 - 20h)
;   level 1, rows 30h-4Fh:  1024 + (j1 - 30h) x 96 + (j2 - 20h)
;   level 2, rows 50h-74h:  (j1 - 50h) x 96 + (j2 - 20h)
; The 32 bytes: 0-7 the left half's top 8 lines, 8-15 the right half's, 16-23 and 24-31 the
; bottom lines. A 16-pixel line is narrowed to the 12 pixels of two half-width cells by joining
; pixel columns 2+3 and 6+7 of each byte (so no stroke is lost).

; glyph_init: nothing to set up (the narrowing table n8tab is in the ROM, n8tab.inc).
glyph_init:
        RET

; font_glyph: A = character code -> HL = its 8 bytes in the machine's font (pixels in bits 7..2).
font_glyph:
        LD      L,A
        LD      H,0
        ADD     HL,HL
        ADD     HL,HL
        ADD     HL,HL
        LD      DE,(CGTABL)
        ADD     HL,DE
        RET

; sjis_jis: D = lead byte, E = trail byte (both valid) -> D = JIS row byte, E = JIS column byte
; (the Shift_JIS definition, JIS X 0208 annex 1).
sjis_jis:
        LD      A,D
        CP      0E0h
        JR      C,.lo
        SUB     40h                 ; E0h-EFh follow 9Fh
.lo:    SUB     81h
        ADD     A,A
        ADD     A,21h
        LD      D,A
        LD      A,E
        CP      9Fh
        JR      C,.odd
        INC     D
        SUB     9Fh-21h
        LD      E,A
        RET
.odd:   CP      80h
        JR      C,.n80
        DEC     A                   ; 7Fh is skipped
.n80:   SUB     40h-21h
        LD      E,A
        RET

; kanji_load: D = JIS row, E = JIS column -> kleft and kright: 16 bytes each (page 0's 8 lines,
; then page 1's), narrowed. Carry set when no kanji ROM answers (all 32 bytes FFh: an open bus).
kanji_load:
        LD      A,E
        SUB     20h
        LD      (k_col),A
        LD      A,D
        CP      50h
        JR      NC,.lv2
        LD      C,KANJI1_LO
        CP      30h
        JR      C,.nk
        SUB     30h
        LD      HL,1024
        JR      .calc
.nk:    SUB     20h
        LD      HL,0
        JR      .calc
.lv2:   LD      C,KANJI2_LO
        SUB     50h
        LD      HL,0
.calc:  PUSH    BC                  ; C = the lower-address port
        LD      E,A
        LD      D,0
        EX      DE,HL               ; HL = the row offset, DE = the base
        ADD     HL,HL
        ADD     HL,HL
        ADD     HL,HL
        ADD     HL,HL
        ADD     HL,HL               ; x 32
        LD      B,H
        LD      C,L
        ADD     HL,HL               ; x 64
        ADD     HL,BC               ; x 96
        ADD     HL,DE
        LD      A,(k_col)
        LD      E,A
        LD      D,0
        ADD     HL,DE               ; the character's index
        POP     BC
        LD      A,L
        AND     3Fh
        OUT     (C),A               ; the lower address
        ADD     HL,HL
        ADD     HL,HL               ; H = index >> 6
        INC     C
        LD      A,H
        OUT     (C),A               ; the upper address
        LD      HL,kbuf
        LD      B,32
        INIR                        ; the 32 bytes from the data port
        ; an open bus reads FFh everywhere: no kanji ROM there
        LD      HL,kbuf
        LD      B,32
        LD      A,0FFh
.ff:    CP      (HL)
        JR      NZ,kanji_narrow
        INC     HL
        DJNZ    .ff
        SCF
        RET
; kanji_narrow: the 32 bytes in kbuf (the kanji ROM's order) -> kleft and kright, narrowed.
kanji_narrow:
        LD      B,0                 ; r = 0..15
.row:   LD      A,B
        CP      8
        LD      HL,kbuf
        JR      C,.top
        LD      HL,kbuf+8           ; bottom: bytes 16-23, 24-31 (r - 8 + 16)
.top:   LD      E,B
        LD      D,0
        ADD     HL,DE               ; left byte
        LD      A,(HL)
        LD      DE,8
        ADD     HL,DE
        LD      E,(HL)              ; right byte
        LD      H,HIGH(n8tab)
        LD      L,A
        LD      C,(HL)              ; left, narrowed
        LD      L,E
        LD      E,(HL)              ; right, narrowed
        ; the destination: (r & 1) xor FIELD_SWAP selects the page, r >> 1 the line
        LD      A,B
        AND     1
        XOR     FIELD_SWAP
        RLCA
        RLCA
        RLCA                        ; x 8
        LD      D,A
        LD      A,B
        SRL     A
        ADD     A,D
        PUSH    BC
        LD      HL,kleft
        ADD     A,L
        LD      L,A
        JR      NC,.k1
        INC     H
.k1:    LD      (HL),C
        LD      BC,kright-kleft
        ADD     HL,BC
        LD      (HL),E
        POP     BC
        INC     B
        LD      A,B
        CP      16
        JR      NZ,.row
        OR      A                   ; no carry
        RET

; kx_find: D = JIS row, E = JIS column -> carry when kanji_extra.inc lists the code, with A = 0 and
; C = CSTERM's own glyph, or A, C = the kanji ROM's code to draw it from; no carry otherwise.
kx_find:
        LD      HL,kx_tab
.l:     LD      A,(HL)
        OR      A
        RET     Z                   ; the end: no carry
        CP      D
        JR      NZ,.next
        INC     HL
        LD      A,(HL)
        DEC     HL
        CP      E
        JR      NZ,.next
        INC     HL
        INC     HL
        LD      A,(HL)
        INC     HL
        LD      C,(HL)
        SCF
        RET
.next:  INC     HL
        INC     HL
        INC     HL
        INC     HL
        JR      .l

; cp437_glyph: A = a code-page-437 byte 80h-AFh or E0h-FFh -> HL = its 8 lines: an accented letter
; composed in kbuf from the machine's own letter and an accent (cp437.inc), or CSTERM's own glyph.
cp437_glyph:
        CP      0E0h
        JR      C,.lo
        SUB     30h                 ; E0h-FFh follow AFh in the table
.lo:    SUB     80h
        LD      L,A
        LD      H,0
        ADD     HL,HL
        LD      DE,cp437_map
        ADD     HL,DE
        LD      A,(HL)              ; the base letter, or 0
        INC     HL
        LD      C,(HL)              ; mode | accent, or the own glyph's number
        OR      A
        JR      NZ,.comp
        LD      L,C
        LD      H,0
        ADD     HL,HL
        ADD     HL,HL
        ADD     HL,HL
        LD      DE,cp437_own
        ADD     HL,DE
        RET
.comp:  PUSH    BC
        CALL    font_glyph          ; HL = the letter's 8 lines
        POP     BC
        LD      DE,kbuf
        PUSH    BC
        LD      BC,8
        LDIR
        POP     BC
        LD      A,C                 ; the accent's 3 bytes: IX
        AND     3Fh
        LD      L,A
        ADD     A,A
        ADD     A,L
        LD      L,A
        LD      H,0
        LD      DE,cp437_acc
        ADD     HL,DE
        BIT     6,C
        JR      NZ,.ced
        BIT     7,C
        JR      NZ,.cap
        LD      A,(HL)              ; a small letter: lines 0 and 1
        LD      (kbuf),A
        INC     HL
        LD      A,(HL)
        LD      (kbuf+1),A
        JR      .done
.cap:   PUSH    HL                  ; a capital: down a line, the accent's one line on top
        LD      HL,kbuf+6
        LD      DE,kbuf+7
        LD      BC,7
        LDDR
        POP     HL
        INC     HL
        INC     HL
        LD      A,(HL)
        LD      (kbuf),A
        JR      .done
.ced:   LD      A,(HL)              ; the cedilla: line 7
        LD      (kbuf+7),A
.done:  LD      HL,kbuf
        RET

; kx_rom_has: D = JIS row, E = JIS column (outside the kanji rows) -> carry when the kanji ROM
; has that code's glyph (kx_rows).
kx_rom_has:
        LD      HL,kx_rows
.l:     LD      A,(HL)
        OR      A
        RET     Z                   ; the end: no carry
        CP      D
        JR      NZ,.n
        INC     HL
        LD      A,E
        CP      (HL)
        JR      C,.n1               ; before the first column
        INC     HL
        LD      A,(HL)
        CP      E
        JR      C,.n2               ; after the last
        SCF
        RET
.n:     INC     HL
.n1:    INC     HL
.n2:    INC     HL
        JR      .l

; kx_load: C = an own glyph's number -> kleft and kright.
kx_load:
        LD      L,C
        LD      H,0
        ADD     HL,HL
        ADD     HL,HL
        ADD     HL,HL
        ADD     HL,HL
        ADD     HL,HL               ; x 32
        LD      DE,kx_glyphs
        ADD     HL,DE
        LD      DE,kbuf
        LD      BC,32
        LDIR
        JP      kanji_narrow

        IF      !MEGA
        INCLUDE "kanji_extra.inc"   ; (the MegaROM's is in bank 1, which stays in: csterm.asm)
        ENDIF

        IF      PETFONT
; pet_glyph: A = a screen code -> kleft and kright (8 bytes each, pixels in bits 7..2): the left
; and right halves of its glyph in the set in force, 8 pixels widened to 12.
pet_glyph:
        LD      L,A
        LD      H,0
        ADD     HL,HL
        ADD     HL,HL
        ADD     HL,HL
        LD      A,(pet_case)
        OR      A
        JR      Z,.u
        LD      DE,800h
        ADD     HL,DE
.u:     LD      DE,petfont
        ADD     HL,DE
        IF      MEGA
        LD      A,BANK(petfont)
        CALL    bank_sel
        ENDIF
        LD      DE,kleft
        LD      B,8
.l:     LD      A,(HL)
        INC     HL
        PUSH    HL
        LD      C,A
        RRCA
        RRCA
        RRCA
        RRCA
        CALL    .w
        LD      (DE),A
        LD      A,C
        CALL    .w
        LD      HL,kright-kleft
        ADD     HL,DE
        LD      (HL),A
        INC     DE
        POP     HL
        DJNZ    .l
        IF      MEGA
        LD      A,1                 ; the messages' bank back
        JP      bank_sel
        ELSE
        RET
        ENDIF
.w:     AND     0Fh                 ; pixels p0-p3 (bits 3-0) -> p0 p0 p1 p2 p2 p3 (bits 7-2)
        LD      HL,pet_wide
        ADD     A,L
        LD      L,A
        LD      A,(HL)
        RET     NC
        INC     H
        LD      A,(HL)
        RET
pet_wide:
        DB      000h,004h,018h,01Ch,020h,024h,038h,03Ch,0C0h,0C4h,0D8h,0DCh,0E0h,0E4h,0F8h,0FCh
        ENDIF
