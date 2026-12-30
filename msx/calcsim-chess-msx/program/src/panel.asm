;==============================================================================
; panel.asm - the screen around the board: menu bar, panel, key block, help
;
; Purpose. The menu bar (top), the panel right of the board (Black's clock,
; the move list, the level and CPU lines, the status bar, White's clock) and
; the key block (bottom), and the help page (F8). Each part is drawn when its
; content changes, never per frame.
;
; Lineage. The key block and the status line are CalcSim Chess C64 LEO II's ("F1 Side
; F5 Level / ? Hint F8 Help", the depth and move after the computer's move),
; given two full rows here, or one row of kanji; the menu bar and the CPU
; line (Z80 3.58 MHz or R800 7.16 MHz on a turbo R) are new on the MSX.
;
; Speed (11 Dec 2026, frames): the move list's seven lines take 13 on the
; NMS 8245 and 17 on the FS-A1ST in Japanese, the help page 69 and 95; they
; were 23 / 29 and 129 / 172 before the text work in text.asm.
;==============================================================================

; ISJA: NZ (A = 1) when the language is Japanese (16-row boxes), Z (A = 0) otherwise
;   Clobbers: AF.
ISJA:   ld      a,(LANG)
        sub     2                       ; LANG 2 = Japanese; with kanji the boxes are 16 rows
        jr      z,.j
        xor     a
        ret
.j:     ld      a,(KANJI)               ; Japanese in half-width kana (no Kanji ROM) uses the Latin layout
        or      a
        ret

;------------------------------------------------------------------------------
; FULLDRW: the whole game screen
;   Clobbers: all registers (outside code is called).
;------------------------------------------------------------------------------
FULLDRW:
        ld      a,C_FRAME               ; the frame colour under everything below the menu bar,
        ld      (FCOL),a
        ld      hl,0
        ld      de,L_MENUH
        ld      bc,512
        ld      a,212 - L_MENUH
        call    FILLH                   ; one HMMV: the VDP fills 512 x 196 pixels by itself
        call    MENUBAR
        call    UNDRAWN                 ; forget the drawn board, so REFRESH draws all 64 squares
        call    LABELS
        call    REFRESH
        ld      a,C_PANEL
        ld      (FCOL),a
        ld      hl,L_PX
        ld      de,L_PY
        ld      bc,L_PW
        ld      a,L_BH
        call    FILLH
        call    DRAWCLKS
        call    DRAWMVS
        call    DRAWINFO
        call    DRAWSTAT
        jr      KEYBLK

; NEXTLNG: the next language (Japanese in kana without a Kanji ROM), all redrawn
;   Clobbers: all registers (outside code is called).
NEXTLNG:
        ld      a,(LANG)
        inc     a
        cp      3                       ; three languages in turn (F2)
        jr      c,.n1
        xor     a
.n1:    ld      (LANG),a
        jr      FULLDRW                 ; every text changes width: the whole screen again

;------------------------------------------------------------------------------
; MENUBAR: the menu titles in one 512 x 16 box
;   Clobbers: AF, BC, DE, HL, IX.
;------------------------------------------------------------------------------
MENUBAR:
        ld      hl,512
        ld      a,16
        ld      d,C_BLACK
        ld      e,C_MENU
        call    TBOX
        ld      a,8                     ; 8 pixels in from the left
        call    TPAD
        ld      a,S_M_GAME
        ld      de,MENUX                ; each title's left edge, for the menus
.m:     push    af
        ld      hl,(TX)
        ex      de,hl
        ld      (hl),e                  ; MENUX[i] = the pen at title i: MNBAR and MNOPEN use
        inc     hl                      ; the titles' measured places, in any language
        ld      (hl),d
        inc     hl
        ld      (MBXP),hl
        pop     af
        push    af
        call    TSTRID
        call    ISJA
        ld      a,14                    ; the gap between titles: 14 pixels in Latin, 8 between
        jr      z,.m1
        ld      a,8                     ; kanji titles, which are wider per character
.m1:    call    TPAD
        pop     af
        inc     a
        ld      de,(MBXP)
        cp      S_M_HELP + 1
        jr      nz,.m
        ld      hl,(TX)                 ; the end of the last title
        ex      de,hl
        ld      (hl),e
        inc     hl
        ld      (hl),d
        ld      bc,0
        ld      de,0
        call    TSHOW                   ; one HMMC for the whole bar
        ld      a,C_DGREY               ; a 1-pixel dark-grey rule under the bar
        ld      (FCOL),a
        ld      hl,0
        ld      de,16
        ld      bc,512
        ld      a,1
        jp      FILLH

;------------------------------------------------------------------------------
; KEYBLK: the key block, yellow, black text
;   Clobbers: AF, BC, DE, HL, IX.
;------------------------------------------------------------------------------
KEYBLK: ld      a,C_YELLOW
        ld      (FCOL),a
        ld      hl,0
        ld      de,L_KEYY
        ld      bc,512
        ld      a,L_KEYH
        call    FILLH
        ld      a,C_BLACK
        ld      (TINK),a
        ld      a,C_YELLOW
        ld      (TPAP),a
        ld      a,8
        ld      (TINDENT),a
        call    ISJA
        jr      z,.lat
        ld      hl,512                  ; the two key lines side by side on one 16-row line:
        ld      a,16                    ; kanji are tall, Latin text fits two 10-row lines
        ld      d,C_BLACK
        ld      e,C_YELLOW
        call    TBOX
        ld      a,8
        call    TPAD
        ld      a,S_KEY1
        call    TSTRID
        ld      a,16
        call    TPAD
        ld      a,S_KEY2
        call    TSTRID
        ld      bc,0
        ld      de,L_KEYY + 2
        call    TSHOW
        jr      .x
.lat:   ld      a,S_KEY1
        call    GETSTR
        ld      bc,0
        ld      de,L_KEYY
        ld      ix,512
        ld      a,10
        call    TLINE
        ld      a,S_KEY2
        call    GETSTR
        ld      bc,0
        ld      de,L_KEYY + 10
        ld      ix,512
        ld      a,10
        call    TLINE
.x:     ld      a,4
        ld      (TINDENT),a
        ret

;------------------------------------------------------------------------------
; DRAWCLKS: both clocks. DRAWCLK: the clock of side A (0 White, 8 Black)
;   Clobbers: AF, BC, DE, HL, IX, AF'.
;------------------------------------------------------------------------------
DRAWCLKS:
        xor     a
        call    DRAWCLK
        ld      a,8
; DRAWCLK: the clock of side A (0 White, 8 Black) beside its side of the board.
DRAWCLK:
        ld      de,L_WCLKY_V
        ld      hl,(CLKW)               ; White's clock at the panel's foot, Black's at its head,
        ld      b,S_WHITE               ; each beside its own side of the board
        or      a
        jr      z,.c1
        ld      de,L_PY
        ld      hl,(CLKB)
        ld      b,S_BLACK
.c1:    ld      (DCY),de
        push    bc
        ld      de,STRB                 ; "m:ss"
        call    MINSEC
        pop     bc
        ld      hl,L_PW
        ld      a,b
        push    af
        ld      a,16
        ld      d,C_BLACK
        ld      e,C_GREY
        call    TBOX
        ld      a,4
        call    TPAD
        pop     af
        call    TSTRID
        ld      hl,STRB
        call    TWIDTH
        ld      hl,L_PW - 4             ; the time right-aligned 4 pixels from the box's edge
        or      a
        sbc     hl,de
        call    TSETX
        ld      hl,STRB
        call    TSTR
        ld      bc,L_PX
        ld      de,(DCY)
        jp      TSHOW
DCY:    DW      0
MBXP:   DW      0
L_WCLKY_V EQU L_P_WCLKY

; MINSEC: HL seconds as "m:ss" at DE
;   Clobbers: AF, BC, DE, HL, IX, AF'.
MINSEC: ld      bc,0                    ; BC = minutes
        ld      a,60                    ; minutes by subtraction: at most a few hundred rounds,
.m:     push    hl                      ; outside the search
        ld      e,a
        ld      d,0
        or      a
        sbc     hl,de
        jr      c,.m1
        pop     de                      ; drop the old value
        inc     bc
        jr      .m
.m1:    pop     hl
        push    hl                      ; HL = seconds 0-59
        ld      h,b
        ld      l,c
        ld      de,STRB
        call    DEC16
        ld      a,':'
        ld      (de),a
        inc     de
        pop     hl
        ld      a,l
        jp      DEC2

;------------------------------------------------------------------------------
; DRAWMVS: the last moves, 7 lines: number, White's SAN, Black's SAN
;   Clobbers: all registers (outside code is called).
;------------------------------------------------------------------------------
DRAWMVS:
        IFDEF   TMEAS
        ld      hl,(FRAMES)
        ld      (TMS+4),hl
        call    .m
        ld      hl,(FRAMES)
        ld      (TMS+6),hl
        ret
.m:
        ENDIF
        ld      a,(STATSV)
        or      a
        jp      nz,DRAWSTS
        call    DMTOP
        ld      (DMFIRST),hl            ; the first line's move index (0-based)
        xor     a
        ld      (DMONE),a
        ld      (DMLINE),a
.line:  ld      hl,L_PW
        ld      a,11
        ld      d,C_BLACK
        ld      e,C_PANEL
        call    TBOX
        ld      hl,(DMFIRST)
        ld      a,(DMLINE)
        ld      e,a
        ld      d,0
        add     hl,de                   ; move index m: plies 2m, 2m+1
        ld      (DMM),hl
        add     hl,hl
        ld      de,(GPLY)
        or      a
        sbc     hl,de
        jr      nc,.show                ; nothing on this line
        ld      hl,(DMM)
        inc     hl
        ld      de,STRB
        call    DEC16                   ; the move number, 1-based
        ld      a,4
        ld      hl,(DMM)
        ld      de,9                    ; one- and two-digit numbers start at different x so the
        or      a
        sbc     hl,de
        jr      nc,.n2
        ld      a,10                    ; dots of the numbers stand in one column
.n2:    ld      l,a
        ld      h,0
        call    TSETX
        ld      hl,STRB
        call    TSTR
        ld      hl,30                   ; White's SAN at x 30, Black's at x 94: two fixed columns
        call    TSETX
        ld      hl,(DMM)
        add     hl,hl                   ; ply 2m: White's move of move m + 1
        call    SANPTR
        ei                              ; (SANPTR leaves them off)
        call    TSTR
        ld      hl,(DMM)
        add     hl,hl
        inc     hl
        ld      de,(GPLY)
        or      a
        sbc     hl,de
        jr      nc,.show
        ld      hl,94
        call    TSETX
        ld      hl,(DMM)
        add     hl,hl
        inc     hl
        call    SANPTR
        ei
        call    TSTR
.show:  ld      a,(DMLINE)
        ld      l,a
        ld      h,0
        ld      d,h
        ld      e,l
        add     hl,hl
        add     hl,de
        add     hl,hl
        add     hl,hl                   ; line y = 12 x the line + the list's top (11-row boxes
        ld      de,L_P_MOVEY            ; on a 12-pixel pitch)
        add     hl,de
        ex      de,hl
        ld      bc,L_PX
        call    TSHOW
        ld      hl,(GPLY)               ; what the list shows now
        ld      (DMPLY),hl
        ld      a,(DMONE)
        or      a
        ret     nz
        ld      a,(DMLINE)
        inc     a
        ld      (DMLINE),a
        cp      L_P_MOVEN
        jp      nz,.line
        ret

; DRAWMVU: the move list after one more ply: its line alone, the lines above moved up by the VDP when the list scrolls. The same picture as DRAWMVS
; draws, in 0.04 s instead of 0.23 (Z80); any other change of the list is drawn by DRAWMVS.
;   Clobbers: all registers (outside code is called).
DRAWMVU:
        ld      a,(STATSV)
        or      a
        jp      nz,DRAWSTS
        ld      hl,(GPLY)
        dec     hl
        ld      de,(DMPLY)              ; (CY 0 since the OR)
        sbc     hl,de
        jp      nz,DRAWMVS
        call    DMTOP
        ld      de,(DMFIRST)
        ld      (DMFIRST),hl
        or      a
        sbc     hl,de
        jr      z,.same                 ; (else one line further)
        ld      ix,L_PX
        ld      iy,L_P_MOVEY + 12
        ld      hl,L_PX
        ld      de,L_P_MOVEY
        ld      bc,L_PW
        ld      a,12 * (L_P_MOVEN - 1) - 1
        call    COPYH
.same:  ld      hl,(DMPLY)              ; the new ply's index
        srl     h
        rr      l
        ld      de,(DMFIRST)
        or      a
        sbc     hl,de
        ld      a,l
        ld      (DMLINE),a
        ld      a,1
        ld      (DMONE),a
        jp      DRAWMVS.line

; DMTOP: HL = the first move shown: the list scrolls so that the last move is on the last of the seven lines (L_P_MOVEN)
;   Clobbers: AF, DE.
DMTOP:  ld      hl,(GPLY)
        inc     hl
        srl     h
        rr      l
        ld      de,L_P_MOVEN
        or      a
        sbc     hl,de
        ret     nc
        ld      hl,0
        ret
DMPLY:  DW      0FFFFh                  ; the plies the list on the screen shows; DRAWMVU adds one to it
DMONE:  DB      0                       ; 1: one line only
DMFIRST:
        DW      0
DMM:    DW      0
DMLINE: DB      0

;------------------------------------------------------------------------------
; DRAWINFO: level, sound, players; the CPU
;   Clobbers: AF, BC, DE, HL, IX.
;------------------------------------------------------------------------------
DRAWINFO:
        ld      de,STRB
        ld      hl,SLV
        call    STRCPY
        ld      a,(LEVEL)
        ld      l,a
        ld      h,0
        push    hl
        call    DEC16
        ld      a,' '
        ld      (de),a
        inc     de
        ld      (de),a
        inc     de
        pop     hl
        ld      bc,LEVSEC
        add     hl,bc                   ; the level's seconds beside its number
        ld      l,(hl)
        ld      h,0
        call    DEC16
        IF AVGLV
        ld      a,(COMPS)               ; two players: '2P' instead of the average, since the computer does not move
        inc     a                       ; (the hint's limit is fixed)
        ld      hl,S2P
        jr      z,.i0
        IF XNET
        call    SLOW1
        ld      a,S_SEC1                ; ".7 s avg.": what the 1 s level takes on a Z80
        jr      z,.s
        ENDIF
        ld      a,S_SEC                 ; " s avg.", in the player's language
.s:     call    GETSTR
.i0:    call    STRCPY
        ELSE
        ld      hl,SSEC
        call    STRCPY
        ld      a,(COMPS)
        cp      0FFh                    ; two players: '2P' instead of the computer's side
        jr      nz,.i1
        ld      hl,S2P
        call    STRCPY
        ENDIF
.i1:    ld      a,(SOUND)
        or      a
        jr      nz,.i2
        ld      hl,SMUTE
        call    STRCPY
.i2:    xor     a
        ld      (de),a
        ld      a,C_DGREY
        ld      (TINK),a
        ld      a,C_PANEL
        ld      (TPAP),a
        ld      hl,STRB
        ld      bc,L_PX
        ld      de,L_P_INFOY
        ld      ix,L_PW
        ld      a,11
        call    TLINE
        ld      hl,SZ80                 ; the CPU line
        ld      a,(CPUM)                ; CPUM 0 Z80, 1/2 R800 (ROM or DRAM mode), 0FFh an MSX2
        cp      1
        jr      c,.i3
        cp      0FFh
        jr      z,.i3
        ld      hl,SR800                ; the clock is named with the CPU, the speed the player
.i3:    ld      bc,L_PX                 ; chose with F10
        ld      de,L_P_INFOY + L_LINEH
        ld      ix,L_PW
        ld      a,11
        call    TLINE
        ld      a,C_BLACK
        ld      (TINK),a
        ret
SLV:    DB      "Lv ", 0
SSEC:   DB      " s", 0
        IF AVGLV
S2P:    DB      " s  2P", 0
        ELSE
S2P:    DB      "  2P", 0
        ENDIF
; NAMEF: the help page's title line and the PGN tag of the computer's side (PGNSTR writes the en dash 94h as "-",
; PGN being Latin-1). "Xaver IV" names the engine of 2026.8, "Xaver III.1" that of 2026.6 and 2026.7 (xaver/engine, ENG_INIT's
; name string): change it with the engine. The test builds of Xaver IV before 2026.8 read "test Xaver IV". 2026.5 carried Xaver III, 2026.4 Xaver II; 2026.2 and 2026.3 carried Xaver 1, the same bytes in both;
; the 2026.1 disk named the engine line LEO IV+.
; From 2026.9 on it carries Xaver V and, for machines on which its network does not run, Xaver IV: there the loader writes "IV" and a 0 over
; the text behind "Xaver " (datload.asm), so that the help page and a saved game name the engine that plays. The texts are RELEASE's (build.sh).
        IF XNET
        INCLUDE "gen/release.inc"
NAMEF:  DB      "CalcSim Chess MSX ", 94h, " ", RELNAME, " "
NAMEH   EQU NAMEF + 14                  ; the help page's: from "MSX" on, the whole line would run into the page's title
NAMEEN: DB      ENGNAME, 0
NAMEIV  EQU NAMEEN + 6
        ELSEIF XAVERIV
NAMEF:  DB      "CalcSim Chess MSX ", 94h, " 2026.8 Xaver IV", 0
NAMEH   EQU NAMEF
        ELSE
        IF AVGLV
NAMEF:  DB      "CalcSim Chess MSX ", 94h, " 2026.7 Xaver III.1", 0
        ELSE
NAMEF:  DB      "CalcSim Chess MSX ", 94h, " 2026.6 Xaver III.1", 0
        ENDIF
NAMEH   EQU NAMEF
        ENDIF
        IF AVGLV
SMUTE:  DB      " ", 93h, 0             ; a down arrow: sound off
        ELSE
SMUTE:  DB      "  ", 93h, 0            ; a down arrow: sound off
        ENDIF
SZ80:   DB      "Z80  3.58 MHz", 0
SR800:  DB      "R800  7.16 MHz", 0

;------------------------------------------------------------------------------
; DRAWSTAT: the status bar: STATID, and after the computer's move its depth and
; move (the CalcSim Chess C64 LEO II status line)
;   Clobbers: AF, BC, DE, HL, IX.
;------------------------------------------------------------------------------
DRAWSTAT:
        ld      hl,L_PW
        ld      a,16
        ld      d,C_WHITE
        ld      e,C_DARK
        call    TBOX
        ld      a,4
        call    TPAD
        ld      a,(STATID)
        call    TSTRID
        ld      a,(STATID)              ; depth and move after the computer's move
        cp      S_THINKING              ; (while it thinks: CBTHINK puts them at THX)
        jr      nz,.n
        ld      hl,(TX)
        ld      de,L_PX + 5             ; 4 pixels after the word, even
        add     hl,de
        res     0,l
        ld      (THX),hl
        jr      .x
.n:     cp      S_SAVING                ; the disk messages and the illegal-move line (a hint's
        jr      c,.n1                   ; line comes with THDEP = 0: HINT clears it)
        cp      S_SCSAVED + 1
        jr      c,.x
.n1:    cp      S_ILLEGAL
        jr      z,.x
        cp      S_DRLIM                 ; the length-limit draw stands alone: its "200 moves"
        jr      z,.x                    ; leaves no room for them (2026.3)
        ld      a,(THDEP)               ; THDEP = 0: no depth to show (a book move, a new game)
        or      a
        jr      z,.x
        call    ISJA                    ; (no room beside the Japanese status words)
        jr      nz,.x
        ld      a,8
        call    TPAD
        ld      a,(THDEP)
        ld      l,a
        ld      h,0
        ld      de,STRB
        call    DEC16
        ld      a,' '
        ld      (de),a
        inc     de
        push    de                      ; the move's place in STRB
        ld      hl,THMV
        call    STRCPY
        xor     a
        ld      (de),a
        ld      hl,STRB                 ; depth and move where both fit, else the move alone,
        call    SFIT                    ; else neither (2026.3 revision 5)
        pop     hl
        call    c,SFIT
.x:     ld      bc,L_PX
        ld      de,L_P_STATY
        jp      TSHOW

; SFIT (calcsim #4413): the string at HL at the pen, if it then ends 4 pixels inside the status box (the margin
; the box keeps on its left); C if it does not fit, and nothing is drawn. Up to revision 4 the
; depth and the move were drawn whatever the room, and the box cut them off: "Your move", a
; two-digit depth and a move such as Nbxd7+ (the knight a figurine) end at pixel 204 of its 164
; (the program's font, 18 Dec 2026).
;   Clobbers: AF, BC, DE, HL, IX.
SFIT:   call    TWIDTH                  ; DE = the width, HL kept
        push    hl
        ld      hl,(TX)
        add     hl,de
        ld      de,-(L_PW - 4 + 1)      ; C: pen + width > L_PW - 4
        add     hl,de
        pop     hl
        ret     c
        jp      TSTR                    ; (ends with OR A: NC)

        IF XAVERIV
; HRIGHT: the text at HL at the right end of a line of the help page, in grey. A = 16 x the line, 0 the title line
;   Clobbers: all registers.
HRIGHT: push    af
        call    TWIDTH
        inc     de                      ; DE = the width, even
        res     0,e
        push    de
        push    hl
        ex      de,hl
        ld      de,C_DGREY * 256 + C_PANEL
        call    ISJA                    ; the line's height and the title line's y, as in HELP's loop
        ld      a,11
        ld      c,24
        jr      z,.n
        ld      a,16
        ld      c,20
.n:     push    bc
        call    TBOX
        pop     bc
        pop     hl
        push    bc
        call    TSTR
        pop     de                      ; E = the title line's y
        pop     bc                      ; BC = the width
        pop     af
        add     a,e
        ld      e,a                     ; DE = the line's y
        ld      d,0
        ld      hl,512 - 16
        or      a
        sbc     hl,bc
        ld      b,h
        ld      c,l
        jp      TSHOW
        ENDIF

;------------------------------------------------------------------------------
; HELP (F8): the keys and the mouse on one page over board and panel; any key,
; a mouse button or a trigger goes back
;   Clobbers: all registers (outside code is called).
;------------------------------------------------------------------------------
HELP:
        IFDEF   TMEAS
        ld      hl,(FRAMES)
        ld      (TMS),hl
        ENDIF
        ld      a,C_PANEL
        ld      (FCOL),a
        ld      hl,0                    ; the help page covers board and panel; the menu bar and
        ld      de,L_MENUH + 1
        ld      bc,512
        ld      a,L_KEYY - L_MENUH - 1  ; the key block stay
        call    FILLH
        ld      a,C_PANEL
        ld      (TPAP),a
        ld      a,16
        ld      (TINDENT),a
        ld      hl,24                   ; HELPY = the line's y (20 in Japanese: 10 rows of 16)
        call    ISJA
        jr      z,.y0
        ld      hl,20
.y0:    ld      (HELPY),hl
        ld      a,S_H0
.l:     push    af                      ; S_H0 (the title line) in the frame colour, S_H9 (the
        ld      b,C_FRAME
        cp      S_H0
        jr      z,.c
        ld      b,C_BLACK
        cp      S_H9                    ; mouse line) in grey, the rest black
        jr      nz,.c
        ld      b,C_DGREY
.c:     ld      a,b
        ld      (TINK),a
        pop     af
        push    af
        call    GETSTR
        ld      bc,0
        ld      de,(HELPY)
        ld      ix,512
        call    ISJA
        ld      a,11
        jr      z,.h
        ld      a,16
.h:     call    TLINE
        ld      hl,(HELPY)
        call    ISJA
        ld      de,16
.s:     add     hl,de                   ; 11 or 16 rows on a 16-pixel pitch
        ld      (HELPY),hl
        pop     af
        inc     a
        cp      S_H9 + 1
        jr      nz,.l
        IF XAVERIV
        ld      a,(RTST)                ; does the engine play with TABLES.BIN, and if not, why (datload.asm)
        add     a,S_HT0
        call    GETSTR
        ld      a,9 * 16                ; beside S_H9, the last line
        call    HRIGHT
        ld      hl,NAMEH                ; the program's name, release and engine line, in the title line
        xor     a
        call    HRIGHT
        ELSE
        ld      hl,NAMEH                ; the program's name, release and engine line
        call    TWIDTH                  ; at the right end of the title line, in grey
        inc     de                      ; DE = the width, even
        res     0,e
        push    de
        push    hl
        ex      de,hl
        ld      de,C_DGREY * 256 + C_PANEL
        call    ISJA                    ; the title line's height and y, as in the loop
        ld      a,11
        ld      bc,24
        jr      z,.n
        ld      a,16
        ld      bc,20
.n:     push    bc
        call    TBOX
        pop     de                      ; DE = y
        pop     hl
        push    de
        call    TSTR
        pop     de
        pop     bc                      ; BC = the width
        ld      hl,512 - 16
        or      a
        sbc     hl,bc
        ld      b,h
        ld      c,l
        call    TSHOW
        ENDIF
        ld      a,4
        ld      (TINDENT),a
        ld      a,C_BLACK
        ld      (TINK),a
        IFDEF   TMEAS
        call    WAITCE                  ; the last command done
        ld      hl,(FRAMES)
        ld      (TMS+2),hl
        ENDIF
.w:     halt                            ; until a key, a button or a trigger
        call    KSCAN
        ld      hl,KEYNOW
        ld      de,KEYPRV
        ld      b,11
.k:     ld      a,(hl)                  ; a key that went down since the last frame ...
        cpl
        ex      de,hl
        and     (hl)
        ex      de,hl
        jr      nz,.x
        inc     hl
        inc     de
        djnz    .k
        call    MSREAD
        and     3                       ; ... or a mouse button ...
        jr      nz,.x
        ld      a,1
        call    JOYRD
        and     30h                     ; ... or a trigger of port 1
        jr      z,.w
.x:     call    KQFLUSH                 ; the key that left the page does nothing else
        jp      FULLDRW
HELPY:  DW      0
