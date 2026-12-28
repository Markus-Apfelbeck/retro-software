;==============================================================================
; title.asm - the title screen
;
; Purpose. CalcSim Chess C64's loading-screen tone, in three languages: the self-ironic
; motto ("Maybe the second-best chess program for the MSX2. But still under
; construction: same 3.58 MHz, but new tricks.") beside a roadwork barrier
; (drawn here from rectangles; no graphics of any other program), the
; copyright, the MicroChess credit and the MIT licence line. The language is
; chosen here (1, 2, 3); RETURN, SPACE, a mouse button or a trigger go on;
; after 12 s it goes on by itself (an unattended boot never waits), and never
; before 3 s (the disk motor stops meanwhile).
;
; Why the title hides the start-up. main.asm draws it (TDRAW) before ENG_INIT
; and the data files load, then waits (TITLEW). Before 11 Dec 2026 the title
; came first and ENG_INIT ran after RETURN, which left the player 1-5 s in
; front of a blank board; now ENG_INIT and the data files (4-5 s on the
; NMS 8245 and the FS-A1ST) pass while the title is read, and TDRAW itself was cut from 112 to 69 frames on the NMS
; 8245 (147 to 98 on the FS-A1ST) by the faster text.
;==============================================================================

; TITLE - draw the title and wait; TITLEW - wait on a title already drawn.
; Out: LANG as chosen. Clobbers AF, BC, DE, HL, IX.
TITLE:  call    TDRAW
TITLEW: ld      a,0A5h                  ; TITLEW: the title already drawn (main.asm)
        ld      (TREADY),a              ; (the test scripts wait for it: a mark, not 1, since
                                        ; the byte may read 1 before BLOAD has put it there)
        ld      hl,(JIFFY)              ; the BIOS's frame counter: the title runs under the BIOS's
        ld      (TT0),hl                ; interrupt, so the disk ROM can stop its motor
.w:     halt
        call    KSCAN
        ld      a,K_1
        ld      b,0
        call    .lang                   ; keys 1, 2, 3 redraw the title in that language at once
        ld      a,K_2
        ld      b,1
        call    .lang
        ld      a,K_3
        ld      b,2
        call    .lang
        ld      hl,(JIFFY)              ; frames since the start
        ld      de,(TT0)
        or      a
        sbc     hl,de
        ld      de,720                  ; 12 s at 60 Hz (14.4 s at 50 Hz): go on
        or      a
        sbc     hl,de
        jr      nc,.done
        add     hl,de
        ld      de,180                  ; never before 3 s (3.6 s at 50 Hz): a key
        or      a                       ; pressed earlier is kept (TGO)
        sbc     hl,de
        jr      nc,.late
        call    .key
        jr      z,.w
        ld      a,1
        ld      (TGO),a                 ; TGO: an early key is remembered and honoured at 3 s
        jr      .w
.late:  ld      a,(TGO)
        or      a
        jr      nz,.done
        call    .key
        jr      nz,.done
        jr      .w
.key:   ld      a,K_RET                 ; NZ: RETURN, SPACE, a mouse button or a trigger
        call    KNEW
        ret     nz
        ld      a,K_SPACE
        call    KNEW
        ret     nz
        call    MSREAD
        and     1
        ret     nz
        ld      a,1
        call    JOYRD
        and     30h
        ret
.done:  ld      a,(ENGOK)
        or      a
        ret     nz
        ld      a,S_NOENG               ; without CHESSENG.BIN there is nothing to play against:
        ld      de,194
        call    TLINEC
        di                              ; say so and stop rather than show a board that never moves
        halt
.lang:  push    bc                      ; key A chooses language B
        call    KNEW
        pop     bc
        ret     z
        ld      a,b
        ld      (LANG),a
        jr      TDRAW
TT0:    DW      0
TGO:    DB      0
TREADY: DB      0               ; A5h: the title waits for keys (the test scripts wait for this mark)

; TDRAW: the title screen in the current language
;   Clobbers: AF, BC, DE, HL, IX.
TDRAW:  ld      a,C_FRAME
        ld      (FCOL),a
        ld      hl,0
        ld      de,0
        ld      bc,512
        ld      a,212
        call    FILLH
        call    ISJA
        ld      a,13                    ; the line pitch: 13 pixels for 11-row Latin text,
        ld      e,40
        jr      z,.j
        ld      a,15                    ; 15 for 16-row kanji, which start higher to fit
        ld      e,34
.j:     ld      (TSTEP),a
        ld      a,e
        ld      (TSTART),a
        ld      a,C_YELLOW
        ld      (TINK),a
        ld      a,S_TITLE
        ld      de,6                    ; y 6: the program's name and release
        call    TLINEC
        ld      a,C_LIGHT
        ld      (TINK),a
        ld      a,S_EDITION
        ld      de,20                   ; y 20: the edition line
        call    TLINEC
        ld      a,(TSTART)
        ld      e,a
        ld      d,0
        ld      a,C_WHITE
        ld      (TINK),a
        ld      a,S_L1
        call    TDLN
        ld      a,S_L2
        call    TDLN
        ld      hl,4
        add     hl,de
        ex      de,hl
        ld      (TBAR),de               ; the barrier stands beside these two lines
        ld      a,C_YELLOW
        ld      (TINK),a
        ld      a,S_L3
        call    TDLN
        ld      a,S_L4
        call    TDLN
        ld      hl,4
        add     hl,de
        ex      de,hl
        ld      a,C_WHITE
        ld      (TINK),a
        ld      a,S_COPY
        call    TDLN
        ld      a,S_L5
        call    TDLN
        ld      a,S_L6
        call    TDLN
        ld      a,C_GREY
        ld      (TINK),a
        ld      a,S_L7
        call    TDLN
        ld      a,S_L8
        call    TDLN
        ld      a,S_L9
        call    TDLN
        call    BARRIER
        ; the language line: "1 English   2 Deutsch   3 " + Japanese in its own script
TLANG:
        ld      a,C_LIGHT
        ld      (TINK),a
        ld      hl,512
        ld      a,16
        ld      d,C_LIGHT
        ld      e,C_FRAME
        call    TBOX
        ld      a,(KANJI)               ; the word in kanji, or in the own half-width kana
        or      a
        ld      hl,NIHONGO
        jr      nz,.k
        ld      hl,JAPKANA
.k:     push    hl
        call    TWIDTH
        push    de
        ld      a,S_LANGQ
        call    GETSTR
        call    TWIDTH
        ex      (sp),hl                 ; swap: HL = the word's width, (SP) = the text pointer
        add     hl,de
        ex      de,hl
        ld      hl,512
        or      a
        sbc     hl,de
        srl     h                       ; x = (512 - width) / 2: centred
        rr      l
        call    TSETX
        pop     hl
        call    TSTR
        pop     hl
        call    TSTR
        ld      bc,0
        ld      de,194
        jp      TSHOW
; TDLN: one line of the title page (TLINEC), then E moves down by TSTEP pixels
; to the next line.
TDLN:   push    de
        call    TLINEC
        pop     de
        ld      a,(TSTEP)
        add     a,e
        ld      e,a
        ret
TSTEP:  DB      13
TSTART: DB      40
TBAR:   DW      0
; 日本語 as Kanji ROM character numbers (JIS 467C, 4B5C, 386C), and its Latin stand-in
NIHONGO:
        DB      1Fh, HIGH6_NI, LOW6_NI, 1Fh, HIGH6_HON, LOW6_HON, 1Fh, HIGH6_GO, LOW6_GO, 0
JAPKANA: DB     0C6h, 0CEh, 0DDh, 0BAh, 0DEh, 0      ; ﾆﾎﾝｺﾞ (kana.py codes)
KJ_NI   EQU 1024 + (46h - 30h) * 96 + (7Ch - 20h) ; the character numbers measured on the turbo R's Kanji
KJ_HON  EQU 1024 + (4Bh - 30h) * 96 + (5Ch - 20h) ; ROMs: 1024 + (row - 30h) x 96 + (cell - 20h)
KJ_GO   EQU 1024 + (38h - 30h) * 96 + (6Ch - 20h)
HIGH6_NI  EQU KJ_NI >> 6
LOW6_NI   EQU KJ_NI & 63
HIGH6_HON EQU KJ_HON >> 6
LOW6_HON  EQU KJ_HON & 63
HIGH6_GO  EQU KJ_GO >> 6
LOW6_GO   EQU KJ_GO & 63

; TNOTE: string A in place of the language line (cleared first: the line can be
; wider than the notice); TLANG draws the language line again
;   Clobbers: AF, BC, DE, HL, IX.
TNOTE:  push    af
        ld      a,C_FRAME
        ld      (FCOL),a
        ld      hl,0
        ld      de,194
        ld      bc,512
        ld      a,16
        call    FILLH
        pop     af
        ld      de,194
                                        ; (on into TLINEC)

; TLINEC: string id A centred across the screen at y DE (11 or 16 rows), ink
; TINK on the frame colour
;   Clobbers: AF, BC, DE, HL, IX.
TLINEC: call    GETSTR
        push    hl
        ld      a,C_FRAME
        ld      (TPAP),a
        call    ISJA
        ld      a,11
        jr      z,.h
        ld      a,16
.h:     pop     hl
        ld      bc,0
        ld      ix,512
        jp      TCENT

; BARRIER: a roadwork barrier right of the "under construction" lines: a lamp,
; a board of yellow and black stripes, two legs (own drawing)
;   Clobbers: AF, BC, DE, HL.
BARRIER:
        ld      hl,(TBAR)
        ld      (BARY),hl
        ld      b,6                     ; six stripes, 8 pixels each, alternating
        ld      hl,440                  ; x 440: right of the motto, within the 512 pixels
.s:     push    bc
        push    hl
        ld      a,b
        and     1
        ld      a,C_YELLOW              ; yellow and black in turn, by the stripe's parity
        jr      z,.s1
        ld      a,C_BLACK
.s1:    ld      (FCOL),a
        ld      de,(BARY)
        ld      bc,8
        ld      a,10
        call    FILLH
        pop     hl
        ld      de,8
        add     hl,de
        pop     bc
        djnz    .s
        ld      a,C_BLACK               ; legs
        ld      (FCOL),a
        ld      hl,446
        ld      de,(BARY)
        ld      a,e
        add     a,10
        ld      e,a
        ld      bc,4
        ld      a,14
        call    FILLH
        ld      hl,474
        ld      de,(BARY)
        ld      a,e
        add     a,10
        ld      e,a
        ld      bc,4
        ld      a,14
        call    FILLH
        ld      a,C_RED                 ; the lamp
        ld      (FCOL),a
        ld      hl,444
        ld      de,(BARY)
        ld      a,e
        sub     5
        ld      e,a
        ld      bc,6
        ld      a,4
        jp      FILLH
BARY:   DW      0
