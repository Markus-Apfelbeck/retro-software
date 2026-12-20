;==============================================================================
; menu.asm - the pull-down menus
;
; Why a menu bar on an 8-bit chess program. CalcSim Chess C64 had only function keys;
; on the MSX, with a mouse and three languages, a menu shows what the keys
; do, in the player's language, and needs no manual. Every item does what a
; key does, and the key is shown at the item's right, so the menu also
; teaches the keys (decided 10 Dec 2026; built 11 Dec 2026).
;
; The menu bar's titles open a list under the bar: by the mouse (press on a
; title; choose by releasing on an item, or click the item), by ESC (the Game
; menu; the arrows move between items and menus, RETURN or SPACE chooses, ESC
; closes) and by the joystick (directions, trigger A chooses, B closes).
;
; The screen under an open menu is kept in VRAM page 1 (MN_SAVEY) by one HMMM
; block copy and put back by another when the menu closes, so nothing below has
; to be redrawn [Yamaha, V9938 Technical Data Book, the HMMM command]. A menu
; is modal: the clocks stop while it is open, and no search runs. Opening one
; takes about 0.5 s on the Z80 (11 Dec 2026), mostly its text; the key queue
; (sys.asm) keeps the presses typed meanwhile.
; The pointer lights a new item only when the command engine is idle, so a
; fast mouse never builds a backlog of VDP commands.
;
; A menu: DB item count, then per item (MNISZ bytes)
;   +0 string id, +1 flags (MF_...), +2 value (passed to the handler in A),
;   +3 DW the variable that marks the item as chosen (0: never marked),
;   +5 DW the handler, +7 DW the key text shown at the right (0: none).
;==============================================================================

MN_SAVEY EQU 320                ; the save-under: VRAM page 1, from y 320
MNMAXI  EQU 6                   ; the most items in one menu (Game, Level): at most 6 x 16 + 3 lines saved
        ASSERT  MN_SAVEY + MNMAXI * 16 + 3 <= SANV / 256, "the menus' save-under reaches the SAN table (defs.asm)"
MNISZ   EQU 9

MF_TR   EQU 01h                 ; only on a turbo R (grey elsewhere)
MF_KJ   EQU 02h                 ; (unused since 11 Dec: Japanese in kana without a Kanji ROM)
MF_BOOL EQU 04h                 ; marked when (variable != 0) == (value != 0)

; MENUX: each title's left edge, and the end of the last (MENUBAR writes it)

;------------------------------------------------------------------------------
; MNBAR: A = the title under the pointer (0-7), 0FFh past the last
;   Clobbers: AF, BC, DE, HL.
;------------------------------------------------------------------------------
MNBAR:  ld      de,MENUX + 2            ; MENUX + 2: each title's right edge is the next one's left
        ld      b,0
.l:     ld      a,(de)
        ld      c,a
        inc     de
        ld      a,(de)
        inc     de
        push    de
        ld      d,a
        ld      e,c
        ld      hl,(MSX)                ; the first title whose right edge lies beyond the pointer
        or      a
        sbc     hl,de
        pop     de
        ld      a,b
        ret     c                       ; is the one under it
        inc     b
        ld      a,b
        cp      8                       ; eight titles on the bar
        jr      c,.l
        ld      a,0FFh
        ret

;------------------------------------------------------------------------------
; MENU: open menu A; B = 1 when opened by a key (the first item lit).
; Returns after an item was chosen (its handler has run) or the menu closed.
;   Clobbers: all registers (outside code is called).
;------------------------------------------------------------------------------
MENU:   ld      (MNIDX),a
        ld      a,b
        ld      (MNKB),a
        ld      a,(MSBT)                ; the press that opened it is still held
        ld      (MNBP),a
        call    DIRS                    ; held triggers and directions do not count
        ld      a,(JOYP)
        ld      (MNJP),a
.open:  call    MNOPEN
.loop:  halt                            ; one frame per round: the menu is modal, the clocks stand
        call    KSCAN                   ; the matrix for the held arrows; the queue for presses
        call    MNMOUSE                 ; A: 0 nothing, 1 choose, 2 close, 3 another menu
        or      a
        jr      nz,.act
        call    MNKEYS
        or      a
        jr      z,.loop
.act:   cp      3                       ; the pointer slid onto another title: that menu instead
        jr      nz,.a1
        call    MNCLOSE
        jr      .open
.a1:    push    af
        call    MNCLOSE
        call    KQFLUSH                 ; keys typed into the menu stay there
        ld      a,0FFh                  ; a press inside the menu is no square press
        ld      (MSDOWN),a
        pop     af
        cp      1
        ret     nz
        ld      a,(MNHI)                ; the chosen item's handler, A = its value
        call    MNITP                   ; the item's 9 bytes: id, flags, value, mark, handler, key
        inc     hl
        inc     hl
        ld      a,(hl)                  ; A = the value
        ld      de,3                    ; +5: the handler's address
        add     hl,de
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        ex      de,hl
        jp      (hl)                    ; the handler returns to MENU's caller

; MNOPEN: geometry of menu MNIDX, save the screen under it, draw it
;   Clobbers: AF, BC, DE, HL, IX, IY.
MNOPEN:
        IF AVGLV                        ; only a pointer that moves from here on lights an item: the menu may open
        call    MNSEEN                  ; under one at rest (calcsim #4642). Opened by the mouse, the pointer is
        ENDIF                           ; on the bar, and entering the list is such a move
        ld      a,(MNIDX)
        add     a,a                     ; MENUS: one pointer per menu, in the bar's order
        ld      hl,MENUS
        add     a,l
        ld      l,a
        jr      nc,.o1
        inc     h
.o1:    ld      a,(hl)
        inc     hl
        ld      h,(hl)
        ld      l,a
        ld      a,(hl)                  ; the item count first, then the items
        ld      (MNCNT),a
        inc     hl
        ld      (MNPTR),hl
        call    ISJA                    ; row height: 13 (Latin), 16 (kanji)
        ld      a,13
        jr      z,.o2
        ld      a,16
.o2:    ld      (MNRH),a
        ld      hl,0                    ; the widest label and the widest key text
        ld      (MNLW),hl
        ld      (MNKW),hl
        xor     a
.w:     ld      (MNI),a
        call    MNITP
        push    hl
        ld      a,(hl)                  ; the label's string id: the width in the current language
        call    GETSTR
        call    TWIDTH
        ld      hl,(MNLW)
        call    MAXHL
        ld      (MNLW),hl
        pop     hl
        ld      de,7                    ; +7: the key text (0: none)
        add     hl,de
        ld      a,(hl)
        inc     hl
        ld      h,(hl)
        ld      l,a
        or      h
        jr      z,.w1
        call    TWIDTH
        ld      hl,(MNKW)
        call    MAXHL
        ld      (MNKW),hl
.w1:    ld      a,(MNI)
        inc     a
        ld      hl,MNCNT
        cp      (hl)
        jr      c,.w
        ld      hl,(MNLW)               ; width = 2 + 18 + label + 16 + key + 10 + 2
        ld      de,(MNKW)
        add     hl,de
        ld      de,48
        add     hl,de
        ld      a,l
        and     0FEh                    ; even: HMMM and HMMV address whole bytes (2 pixels)
        ld      l,a
        ld      (MNW),hl
        ld      a,(MNIDX)               ; x = the title's left edge - 4, even, on the screen
        add     a,a
        ld      hl,MENUX
        add     a,l
        ld      l,a
        jr      nc,.x1
        inc     h
.x1:    ld      a,(hl)
        inc     hl
        ld      h,(hl)
        ld      l,a
        ld      de,4                    ; 4 pixels left of the title, clipped at the left edge ...
        or      a
        sbc     hl,de
        jr      nc,.x2
        ld      hl,0
.x2:    res     0,l
        push    hl
        ld      de,(MNW)
        add     hl,de
        ld      de,512 + 1              ; ... and moved left if it would leave the screen's 512
        or      a
        sbc     hl,de
        pop     hl
        jr      c,.x3
        ld      hl,512
        ld      de,(MNW)
        or      a
        sbc     hl,de
.x3:    ld      (MNX),hl
        ld      a,(MNCNT)               ; height = rows + 1 above + 2 below
        ld      e,a
        ld      a,(MNRH)
        call    MULAE
        ld      a,l
        add     a,3                     ; 1 pixel above the first row, 2 below the last
        ld      (MNH),a
        ; the screen under it to page 1
        ld      ix,(MNX)                ; one HMMM saves the whole rectangle under the menu in
        ld      iy,L_MENUH              ; VRAM page 1, so closing redraws nothing
        ld      hl,(MNX)
        ld      de,MN_SAVEY
        ld      bc,(MNW)
        ld      a,(MNH)
        call    COPYH
        ; the frame (dark grey), then the items
        ld      a,C_DGREY
        ld      (FCOL),a
        ld      hl,(MNX)
        ld      de,L_MENUH
        ld      bc,(MNW)
        ld      a,(MNH)
        call    FILLH                   ; a 2-pixel frame in dark grey, then the paper
        ld      a,C_MENU                ; the paper inside
        ld      (FCOL),a
        ld      hl,(MNX)
        inc     hl
        inc     hl
        ld      de,L_MENUH + 1
        ld      bc,(MNW)
        dec     bc
        dec     bc
        dec     bc
        dec     bc
        ld      a,(MNH)
        sub     3
        call    FILLH
        ld      a,0FFh
        ld      (MNHI),a
        IF AVGLV = 0
        ld      hl,(MSX)                ; the pointer counts as moved at the first look
        dec     hl                      ; MNLX <> MSX: the first MNMOUSE round looks at the pointer
        ld      (MNLX),hl
        ENDIF
        xor     a
.d:     push    af
        call    MNDITEM
        pop     af
        inc     a
        ld      hl,MNCNT
        cp      (hl)
        jr      c,.d
        ld      a,(MNKB)                ; opened by a key: the first item that can be chosen
        or      a
        ret     z
        ld      b,1                     ; B = +1: forward from 'none' to the first enabled item
        jp      MNSTEP

; MNCLOSE: the screen under the menu back
;   Clobbers: AF, BC, DE, HL, IX, IY.
MNCLOSE:
        ld      ix,(MNX)                ; the saved rectangle back: one HMMM, the VDP's work
        ld      iy,MN_SAVEY
        ld      hl,(MNX)
        ld      de,L_MENUH
        ld      bc,(MNW)
        ld      a,(MNH)
        call    COPYH
        jp      WAITCE                  ; and wait for it, so nothing draws over it half-done

; MNITP: HL = item A of the open menu
;   Clobbers: F, DE, HL.
MNITP:  ld      l,a
        ld      h,0                     ; HL = 9 x A (MNISZ = 9) + the menu's first item
        ld      d,h
        ld      e,l
        add     hl,hl
        add     hl,hl
        add     hl,hl
        add     hl,de
        ld      de,(MNPTR)
        add     hl,de
        ret

; MULAE: HL = A x E (small numbers)
;   Clobbers: AF, D, HL.
MULAE:  ld      hl,0
        ld      d,0
        or      a
        ret     z
.m:     add     hl,de                   ; repeated addition: A is a row count (at most 9)
        dec     a
        jr      nz,.m
        ret

; MAXHL: HL = the larger of HL and DE (unsigned)
;   Clobbers: AF, DE, HL.
MAXHL:  push    hl
        or      a
        sbc     hl,de
        pop     hl
        ret     nc
        ex      de,hl
        ret

; MNENA: Z when item MNIP can be chosen on this machine
;   Clobbers: AF, B, HL.
MNENA:  ld      hl,(MNIP)
        inc     hl
        ld      b,(hl)
        bit     0,b                     ; MF bit 0: the item needs a turbo R (the CPU items)
        jr      z,.e1
        ld      a,(CPUM)
        cp      0FFh                    ; an MSX2 shows them in grey and never chooses them
        jr      z,.no
.e1:
.yes:   xor     a
        ret
.no:    ld      a,1
        or      a
        ret

; MNCHK: Z when item MNIP is the current choice (a bullet before it)
;   Clobbers: AF, BC, D, HL.
MNCHK:  ld      hl,(MNIP)
        inc     hl
        ld      b,(hl)                  ; flags
        inc     hl
        ld      c,(hl)                  ; value
        inc     hl
        ld      a,(hl)
        inc     hl
        ld      h,(hl)
        ld      l,a
        or      h                       ; no variable: never marked
        jr      z,.no
        ld      a,(hl)
        bit     2,b                     ; MF bit 2: a flag item, marked when the variable and the
        jr      z,.cmp
        or      a                       ; as booleans
        jr      z,.b0
        ld      a,1
.b0:    ld      d,a
        ld      a,c
        or      a
        jr      z,.b1
        ld      a,1
.b1:    cp      d
        ret
.cmp:   cp      c                       ; else marked when the variable holds this item's value
        ret
.no:    ld      a,1
        or      a
        ret

;------------------------------------------------------------------------------
; MNDITEM: draw item A (never lit: MNSETHI lights an item by XOR afterwards).
; The menu's paper is filled when it opens; only the text's own width goes
; through HMMC (the CPU sends every byte of a text box, the fill costs the
; VDP alone).
;   Clobbers: AF, BC, DE, HL, IX.
;------------------------------------------------------------------------------
MNDITEM:
        ld      (MNI),a
        call    MNITP
        ld      (MNIP),hl
        ld      e,a                     ; MNIY = the item's top
        ld      a,(MNRH)
        call    MULAE
        ld      de,L_MENUH + 1
        add     hl,de
        ld      (MNIY),hl
        ld      a,C_BLACK
        ld      (MNINK),a
        call    MNENA
        jr      z,.c1
        ld      a,C_GREY                ; not available here: grey, no bullet
        ld      (MNINK),a
        jr      .nb
.c1:    call    MNCHK                   ; the current choice: a bullet
        jr      nz,.nb
        ld      hl,(MNX)
        ld      bc,8
        add     hl,bc
        ld      b,h
        ld      c,l
        ld      hl,MNBUL
        call    MNTXT
.nb:    ld      hl,(MNIP)               ; the label
        ld      a,(hl)
        call    GETSTR
        push    hl
        ld      hl,(MNX)
        ld      bc,20                   ; the label 20 pixels in, after the bullet's column
        add     hl,bc
        ld      b,h
        ld      c,l
        pop     hl
        call    MNTXT
        ld      hl,(MNIP)               ; the key, right-aligned
        ld      de,7
        add     hl,de
        ld      a,(hl)
        inc     hl
        ld      h,(hl)
        ld      l,a
        or      h
        ret     z
        push    hl
        call    TWIDTH
        ld      hl,(MNX)
        ld      bc,(MNW)
        add     hl,bc
        ld      bc,-12                  ; 12 pixels from the right edge, the key's own width left
        add     hl,bc
        or      a
        sbc     hl,de
        res     0,l                     ; even: the text box starts on a whole byte
        ld      b,h
        ld      c,l
        pop     hl
        ; fall through
; MNTXT: string HL in a box of its own width at (BC even, MNIY), ink MNINK
;   Clobbers: AF, BC, DE, HL, IX.
MNTXT:  push    bc
        push    hl
        call    TWIDTH
        ex      de,hl
        inc     hl
        inc     hl                      ; +2 and even: the box is a whole number of bytes
        res     0,l
        ld      a,(MNINK)
        ld      d,a
        ld      e,C_MENU
        ld      a,(MNRH)
        call    TBOX
        ld      a,(MNRH)                ; Latin rows: the glyphs one row down
        cp      13
        jr      nz,.o
        ld      a,1
        ld      (TLOFF),a
.o:     pop     hl
        call    TSTR
        pop     bc
        ld      de,(MNIY)
        jp      TSHOW
MNBUL:  DB      8Eh, 0
MNIY:   DW      0
MNINK:  DB      0

; MNSETHI: light item A (0FFh: none) and put the old one back. Lighting is an
; LMMV with XOR 13 over the item's row: paper 12 -> 1 (black), ink 1 -> 12,
; so the same command lights and unlights [V9938 Technical Data Book, logical
; operations].
;   Clobbers: AF, BC, DE, HL.
MNSETHI:
        ld      b,a
        ld      a,(MNHI)
        cp      b
        ret     z
        ld      c,a
        ld      a,b
        ld      (MNHI),a
        push    bc
        ld      a,c
        call    MNXOR
        pop     bc
        ld      a,b
; MNXOR: invert menu item A (0FFh: none) with the VDP's XOR, so the same call
; lights and unlights it.
MNXOR:  cp      0FFh
        ret     z
        ld      e,a
        ld      a,(MNRH)
        call    MULAE
        ld      de,L_MENUH + 1
        add     hl,de
        ex      de,hl
        ld      hl,(MNX)
        inc     hl
        inc     hl
        ld      bc,(MNW)
        dec     bc
        dec     bc
        dec     bc
        dec     bc
        ld      a,(MNRH)
        call    SETDST
        ld      a,C_MENU XOR C_BLACK    ; XOR 13 swaps paper 12 and ink 1 and leaves other
        ld      (CMDB+12),a
        ld      a,83h                   ; colours distinct: the same command unlights the row
        ld      (CMDB+14),a
        jp      VCMD                    ; 15 register bytes; the VDP recolours the row alone

; MNSTEP: B = +1 or -1: the next item that can be chosen, round the end
;   Clobbers: AF, BC, DE, HL.
MNSTEP: ld      a,(MNCNT)
        ld      c,a
        ld      a,(MNHI)
        cp      0FFh
        jr      nz,.s
        ld      a,b                     ; nothing lit yet: forward starts before item 0,
        cp      1
        ld      a,0FFh
        jr      z,.s
        ld      a,c                     ; backward after the last
.s:     ld      e,c                     ; E counts the tries: a menu with no enabled item ends
.l:     add     a,b                     ; after one round instead of looping
        cp      0FFh
        jr      nz,.l1                  ; below 0: wrap to the last
        ld      a,c
        dec     a
.l1:    cp      c
        jr      c,.l2                   ; past the last: wrap to 0
        xor     a
.l2:    push    af
        push    bc
        push    de
        call    MNITP
        ld      (MNIP),hl
        call    MNENA
        pop     de
        pop     bc
        jr      z,.ok
        pop     af
        dec     e
        jr      nz,.l
        ret
.ok:    pop     af
        jp      MNSETHI

; MNPT: A = the item under the pointer, 0FFh outside the menu
;   Clobbers: AF, BC, DE, HL.
MNPT:   ld      hl,(MSX)
        ld      de,(MNX)
        or      a
        sbc     hl,de
        jr      c,.no
        ld      de,(MNW)
        or      a
        sbc     hl,de
        jr      nc,.no
        ld      a,(MSY)
        sub     L_MENUH + 1
        jr      c,.no
        ld      c,0
        ld      b,a
        ld      a,(MNRH)
        ld      e,a
        ld      a,b
.d:     sub     e                       ; the row: (y - top) / row height, by subtraction
        jr      c,.r
        inc     c
        jr      .d
.r:     ld      a,(MNCNT)
        ld      b,a
        ld      a,c
        cp      b
        ret     c
.no:    ld      a,0FFh
        ret

        IF AVGLV
; MNSEEN: the pointer has been looked at where it is now
;   Clobbers: A, HL.
MNSEEN: ld      hl,(MSX)
        ld      (MNLX),hl
        ld      a,(MSY)
        ld      (MNLY),a
        ret
        ENDIF

;------------------------------------------------------------------------------
; MNMOUSE: the pointer and the buttons in an open menu.
; Out: A = 0 nothing, 1 choose MNHI, 2 close, 3 open menu MNIDX instead.
;   Clobbers: AF, BC, DE, HL.
;------------------------------------------------------------------------------
MNMOUSE:
        call    MSPOLL                  ; moves the pointer (its event is not used here)
        ld      a,(MOUSE)               ; no mouse in port 1: the keys and the joystick only
        or      a
        ret     z
        call    VSTAT2                  ; the VDP still lighting: look again next frame
        rra                             ; (the light follows the pointer without a backlog)
        jr      c,.btn
        ld      hl,(MSX)                ; moved: light the item under it
        ld      de,(MNLX)
        or      a
        sbc     hl,de
        jr      nz,.mv
        ld      a,(MSY)
        ld      b,a
        ld      a,(MNLY)
        cp      b
        jr      z,.btn
.mv:
        IF AVGLV
        call    MNSEEN
        ELSE
        ld      hl,(MSX)
        ld      (MNLX),hl
        ld      a,(MSY)
        ld      (MNLY),a
        ENDIF
        call    MNPT                    ; only a moved pointer re-lights: a still pointer costs
        cp      0FFh                    ; no VDP command per frame
        jr      z,.btn
        ld      (MNI),a
        call    MNITP
        ld      (MNIP),hl
        call    MNENA
        ld      a,0FFh                  ; a disabled item under the pointer lights nothing
        jr      nz,.mv1
        ld      a,(MNI)
.mv1:   call    MNSETHI
.btn:   ld      a,(MSBT)
        ld      c,a                     ; C = buttons now, B = before
        ld      a,(MNBP)
        ld      b,a
        ld      a,c
        ld      (MNBP),a
        ld      a,(MSY)
        cp      L_MENUH                 ; the pointer on the menu bar (y < L_MENUH)
        jr      nc,.nb
        bit     0,c                     ; on the bar with the button down
        jr      z,.zero
        push    bc
        call    MNBAR
        pop     bc
        cp      0FFh
        jr      z,.zero
        ld      d,a
        ld      a,(MNIDX)
        cp      d
        jr      z,.same
        ld      a,d                     ; another title: its menu
        ld      (MNIDX),a
        xor     a
        ld      (MNKB),a
        ld      a,3
        ret
.same:  ld      a,b                     ; a new press on the open title closes it
        cpl
        and     c
        rra
        jr      nc,.zero
        ld      a,2
        ret
.nb:    ld      a,b                     ; new presses
        cpl
        and     c
        and     3                       ; bit 0 left, bit 1 right button
        jr      z,.rel
        bit     1,a                     ; the right button closes
        jr      nz,.cl
        call    MNPT                    ; a press outside closes
        cp      0FFh
        jr      z,.cl
        jr      .zero                   ; inside: the release chooses
.cl:    ld      a,2
        ret
.rel:   ld      a,c                     ; the left button released over an item
        cpl                             ; a release, not a press, chooses: the mouse habit of
        and     b                       ; pressing on the title and letting go on the item
        rra
        jr      nc,.zero
        call    MNPT
        cp      0FFh
        jr      z,.zero
        ld      a,(MNHI)
        cp      0FFh                    ; the item must be lit (enabled) to be chosen
        jr      z,.zero
        ld      a,1
        ret
.zero:  xor     a
        ret

;------------------------------------------------------------------------------
; MNKEYS: keys and the joystick in an open menu (A as MNMOUSE)
;   Clobbers: AF, BC, DE, HL.
;------------------------------------------------------------------------------
MNKEYS: call    KGET                    ; keys from the queue, one per frame
        cp      K_ESC
        jp      z,.cl
        cp      K_RET
        jr      z,.ch
        cp      K_SPACE
        jr      z,.ch
        ld      c,1                     ; the arrows become DIRS bits (1 up, 2 down, 4 left,
        cp      K_UP
        jr      z,.j0
        ld      c,2
        cp      K_DOWN
        jr      z,.j0
        ld      c,4
        cp      K_LEFT
        jr      z,.j0
        ld      c,8
        cp      K_RIGHT                 ; 8 right), so keys and joystick share one path
        jr      z,.j0
        ld      c,0
.j0:    push    bc
        call    DIRS                    ; JOYP = the joystick lines
        pop     bc
        ld      a,(JOYP)                ; new joystick lines
        ld      b,a
        ld      a,(MNJP)
        ld      d,a
        ld      a,b
        ld      (MNJP),a
        ld      a,d
        cpl
        and     b                       ; D = joystick lines that went down this frame
        ld      d,a
        and     0Fh
        or      c
        ld      c,a                     ; C = the directions (keys or joystick)
        ld      a,d
        bit     4,a                     ; bit 4: trigger A chooses
        jr      nz,.ch
        bit     5,a                     ; bit 5: trigger B closes
        jr      nz,.cl
        bit     0,c
        jr      nz,.up
        bit     1,c
        jr      nz,.dn
        bit     2,c
        jr      nz,.lf
        bit     3,c
        jr      nz,.rt
        xor     a
        ret
.up:    ld      b,-1
        jr      .mv
.dn:    ld      b,1
.mv:    call    MNSTEP
        xor     a
        ret
.lf:    ld      a,(MNIDX)
        dec     a
        jp      p,.sw                   ; left from the first menu wraps to the last
        ld      a,7
        jr      .sw
.rt:    ld      a,(MNIDX)
        inc     a
        and     7                       ; right from the last wraps to the first (8 menus)
.sw:    ld      (MNIDX),a
        ld      a,1
        ld      (MNKB),a                ; MNKB = 1: the new menu opens with its first item lit
        ld      a,3
        ret
.ch:    ld      a,(MNHI)
        cp      0FFh
        jr      z,.z
        ld      a,1
        ret
.z:     xor     a
        ret
.cl:    ld      a,2
        ret

;------------------------------------------------------------------------------
; The handlers (A = the item's value). Clobbers: all registers, each (they reach
; the engine, the disk and the screen).
;------------------------------------------------------------------------------
MH_KEY: ld      b,a                     ; a menu item is its key: one action, one code path
        ld      c,0
        ld      a,EV_KEY
        jp      EVENT
MH_SKEY:
        ld      b,a                     ; as SHIFT + the key A
        ld      c,1
        ld      a,EV_KEY
        jp      EVENT
MH_LEVEL:
        ld      (LEVEL),a
        jp      DRAWINFO
MH_SIDE:
        ld      (COMPS),a
        xor     a
        ld      (PAUSE),a
        jp      CLRDRAW
MH_CPU: call    CPUSET
        jp      DRAWINFO
MH_LANG:
        ld      (LANG),a
        jp      FULLDRW
MH_SOUND:
        ld      (SOUND),a
        jp      DRAWINFO
; MH_PGN, MH_SAVE, MH_LOAD: the disk items; the status line says how it went
; (a disk error leaves the game as it was: disk.asm DSKCALL, save.asm)
;   Clobbers: all registers (outside code is called).
MH_PGN: ld      hl,PGNSAVE
        jr      MHSV
MH_SAVE:
        ld      hl,GMSAVE
MHSV:   ld      a,S_SAVING
        call    MHDO
        ld      b,S_SAVED
        jr      MHDISK
MH_LOAD:
        ld      a,S_LOADING
        ld      hl,GMLOAD
        call    MHDO
        ld      b,S_LOADED
        or      a                       ; a load that failed leaves the game as it was
        jr      nz,MHDISK
        ld      a,b
        ld      (STATID),a
        jp      FULLDRW                 ; the loaded game may be turned and in another place
; MHDO: status A, then call HL; A = its DK_*. Clobbers all registers.
MHDO:   ld      (STATID),a
        push    hl
        call    DRAWSTAT
        pop     hl
        jp      (hl)
; MHDISK: the status line for DK_* A, B = the message for DK_OK
;   Clobbers: AF, BC, DE, HL, IX.
MHDISK: or      a
        jr      z,.ok
        ld      e,a
        ld      d,0
        ld      hl,MHDKS
        add     hl,de
        ld      b,(hl)                  ; DK_* -> its message (MHDKS)
.ok:    ld      a,b
        ld      (STATID),a
        jp      DRAWSTAT
MHDKS:  DB      0, S_DWP, S_DNONE, S_DFULL, S_DERR, S_DNOF, S_DBAD
        IFDEF   CART
        DB      S_DNODRV                ; DK_NODRV
        ENDIF
MH_NAME:
        jp      NAMEIN

;------------------------------------------------------------------------------
; The menus, in the order of the menu bar's titles. Each: the item count, then per item DB string id,
; flags (bit 0: turbo R only, bit 2: a flag item), value; DW the variable that marks it, the handler, the key text.
;------------------------------------------------------------------------------
; (no menu holds more than MNMAXI items: the save-under's height, below the SAN table in VRAM)
MENUS:  DW      MN_GAME, MN_LEVEL, MN_SIDE, MN_MOVE, MN_VIEW, MN_LANG, MN_SOUND, MN_HELP

MN_GAME:
        DB      6
        DB      S_I_NEW, 0, K_F2
        DW      0, MH_SKEY, KT_F7
        DB      S_I_SAVE, 0, 0
        DW      0, MH_SAVE, 0
        DB      S_I_LOAD, 0, 0
        DW      0, MH_LOAD, 0
        DB      S_I_PGN, 0, 0
        DW      0, MH_PGN, 0
        DB      S_I_NAME, 0, 0
        DW      0, MH_NAME, 0
        DB      S_I_STATS, 0, K_F1
        DW      STATSV, MH_SKEY, KT_F6
MN_LEVEL:
        DB      6
        DB      S_I_LV1, 0, 1
        DW      LEVEL, MH_LEVEL, 0
        DB      S_I_LV2, 0, 2
        DW      LEVEL, MH_LEVEL, 0
        DB      S_I_LV3, 0, 3
        DW      LEVEL, MH_LEVEL, 0
        DB      S_I_LV4, 0, 4
        DW      LEVEL, MH_LEVEL, 0
        DB      S_I_LV5, 0, 5
        DW      LEVEL, MH_LEVEL, 0
        DB      S_I_LV6, 0, 6
        DW      LEVEL, MH_LEVEL, 0
MN_SIDE:
        DB      4
        DB      S_I_CBLACK, 0, 8
        DW      COMPS, MH_SIDE, 0
        DB      S_I_CWHITE, 0, 0
        DW      COMPS, MH_SIDE, 0
        DB      S_I_TWOP, 0, 0FFh
        DW      COMPS, MH_SIDE, KT_F9
        DB      S_I_NOW, 0, K_F1
        DW      0, MH_KEY, KT_F1
MN_MOVE:
        DB      3
        DB      S_I_BACK, 0, K_MINUS
        DW      0, MH_KEY, KT_MINUS
        DB      S_I_FWD, 0, K_EQU
        DW      0, MH_SKEY, KT_PLUS
        DB      S_I_HINT, 0, K_SLASH
        DW      0, MH_KEY, KT_QUEST
MN_VIEW:
        DB      3
        DB      S_I_FLIP, MF_BOOL, 1
        DW      FLIP, MH_KEY2, KT_F3
        DB      S_I_Z80, MF_TR | MF_BOOL, 0
        DW      CPUM, MH_CPU, 0
        DB      S_I_R800, MF_TR | MF_BOOL, 1
        DW      CPUM, MH_CPU, KT_F10
MN_LANG:
        DB      3
        DB      S_I_EN, 0, 0
        DW      LANG, MH_LANG, 0
        DB      S_I_DE, 0, 1
        DW      LANG, MH_LANG, 0
        DB      S_NIHONGO, 0, 2
        DW      LANG, MH_LANG, 0
MN_SOUND:
        DB      2
        DB      S_I_SON, 0, 1
        DW      SOUND, MH_SOUND, KT_F4
        DB      S_I_SOFF, 0, 0
        DW      SOUND, MH_SOUND, 0
MN_HELP:
        DB      1
        DB      S_H0, 0, K_F3
        DW      0, MH_SKEY, KT_F8

; F3 from the View menu: a key handler (the value is the flag, not the key)
;   Clobbers: all registers (outside code is called).
MH_KEY2:
        ld      a,K_F3
        jp      MH_KEY

KT_F1:  DB      "F1", 0
KT_F3:  DB      "F3", 0
KT_F4:  DB      "F4", 0
KT_F6:  DB      "F6", 0
KT_F7:  DB      "F7", 0
KT_F8:  DB      "F8", 0
KT_F9:  DB      "F9", 0
KT_F10: DB      "F10", 0
KT_MINUS:
        DB      "-", 0
KT_PLUS:
        DB      "+", 0
KT_QUEST:
        DB      "?", 0

; the open menu
MNIDX:  DB      0
MNKB:   DB      0
MNPTR:  DW      0
MNCNT:  DB      0
MNRH:   DB      0
MNX:    DW      0
MNW:    DW      0
MNH:    DB      0
MNHI:   DB      0FFh
MNI:    DB      0
MNIP:   DW      0
MNLW:   DW      0
MNKW:   DW      0
MNBP:   DB      0
MNJP:   DB      0
MNLX:   DW      0
MNLY:   DB      0
