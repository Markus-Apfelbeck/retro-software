;==============================================================================
; input.asm - the player's input: keyboard, MSX mouse, joystick
;
; Purpose. One routine, POLL, turns the three devices into one stream of
; events, so the game loop does not care which device the player uses. The
; keyboard is read directly from the matrix through the PPI (sys.asm), the
; mouse through the PSG's general-purpose port (four nibbles per reading:
; X high, X low, Y high, Y low, each presented by a change of pin 8) and the
; joystick through the same ports [1].
;
; Why three devices. CalcSim Chess C64 had the keyboard and a joystick; the MSX2
; standard adds the mouse on the same general-purpose ports, and pointing at
; a square is the natural way to move a piece. All three stay usable at once: the pointer hides the keyboard
; cursor, the cursor reappears at the next arrow press. A port that answers
; FFh, FFh for 8 frames has no mouse, and the joystick on port 1 works then.
;
; Two details that came from tests on the exhibit (11 Dec 2026): arrow keys
; pressed while the program is busy (ENG_INIT, a menu opening) arrive from the
; key queue and must not move the cursor twice when the same arrow is also
; still held (ARRSKP); and a mouse click shorter than a long drawing is caught
; by the interrupt's button latch (sys.asm ISRUI, MSPOLL).
;
; [1] ASCII Corporation, MSX2 Technical Handbook (Tokyo: ASCII, 1987), ch. 5:
;     the keyboard matrix, the general-purpose ports, the mouse.
;==============================================================================

EV_NONE   EQU 0
EV_SEL    EQU 1
EV_DROP   EQU 2
EV_CANCEL EQU 3
EV_KEY    EQU 4
EV_MOVED  EQU 5
EV_MENU   EQU 6
EV_UP     EQU 7               ; the left button released over the square it was pressed on

; key codes: row x 8 + bit [MSX2 Technical Handbook, the keyboard matrix]
K_F1    EQU 6*8+5
K_F2    EQU 6*8+6
K_F3    EQU 6*8+7
K_F4    EQU 7*8+0
K_F5    EQU 7*8+1
K_ESC   EQU 7*8+2
K_BS    EQU 7*8+5
K_RET   EQU 7*8+7
K_SPACE EQU 8*8+0
K_HOME  EQU 8*8+1
K_LEFT  EQU 8*8+4
K_UP    EQU 8*8+5
K_DOWN  EQU 8*8+6
K_RIGHT EQU 8*8+7
K_SHIFT EQU 6*8+0
K_MINUS EQU 1*8+2
K_EQU   EQU 1*8+3               ; '=' (international; '+' with SHIFT), '^' (Japanese)
K_SEMI  EQU 1*8+7               ; ';' ('+' with SHIFT on the Japanese layout)
K_SLASH EQU 2*8+4               ; '/' ('?' with SHIFT)
K_1     EQU 0*8+1
K_2     EQU 0*8+2
K_3     EQU 0*8+3
K_N     EQU 4*8+3
K_Y     EQU 5*8+6

; the keys reported as EV_KEY
KLIST:  DB      K_F1, K_F2, K_F3, K_F4, K_F5, K_ESC, K_BS, K_RET, K_SPACE, K_HOME
        DB      K_MINUS, K_EQU, K_SEMI, K_SLASH, K_1, K_2, K_3, K_N, K_Y, 0FFh

;------------------------------------------------------------------------------
; POLL - one input event; called once per frame while the program waits for
; the player
;
;   Out:      A = the event, B = its square (0-63) or key:
;               EV_NONE   nothing
;               EV_SEL    a square chosen (mouse press, SPACE/RETURN on the
;                         cursor, trigger A)
;               EV_DROP   the left button released over another square (a drag)
;               EV_CANCEL right button, trigger B
;               EV_KEY    a key went down (B = row x 8 + bit, C = 1 with SHIFT)
;               EV_MOVED  the cursor or the pointer moved (the board may need
;                         a refresh)
;               EV_MENU   the left button on the menu bar (B = x / 2)
;             The arrows and the joystick move the cursor, repeating after 20
;             frames and then every 4.
;   Clobbers: AF, BC, DE, HL.
;------------------------------------------------------------------------------
POLL:   xor     a
        ld      (SELSRC),a
        call    KSCAN
        call    MSPOLL
        or      a
        ret     nz
        ; cursor keys and joystick (with repeat)
        call    DIRS                    ; A = direction bits (1 up, 2 down, 4 left, 8 right)
        or      a
        jr      z,.norep
        ld      b,a
        ld      a,(REPK)
        cp      b
        ld      a,b
        jr      nz,.first
        ld      hl,REPT
        dec     (hl)
        jr      nz,.keys
        ld      (hl),4
        jr      .move
.first: ld      (REPK),a
        ld      a,20
        ld      (REPT),a
        ld      a,(KEYNOW+8)            ; the arrow keys down now: their queued presses
        cpl                             ; are this move (skipped once in .k0)
        and     0F0h
        ld      hl,ARRSKP
        or      (hl)
        ld      (hl),a
        ld      a,b
.move:  call    CURMOVE
        ld      a,EV_MOVED
        ret
.norep: ld      (REPK),a                ; 0: nothing held
.keys:  ; joystick triggers
        ld      a,(JOYP)
        ld      b,a
        ld      a,(JOYPV)
        cpl
        and     b                       ; new presses
        ld      c,a
        ld      a,b
        ld      (JOYPV),a
        bit     4,c
        jr      z,.j1
        ld      a,1
        ld      (CURV),a
        ld      a,(CURSQ)
        ld      b,a
        ld      a,EV_SEL
        ret
.j1:    bit     5,c
        jr      z,.k0
        ld      a,EV_CANCEL
        ret
.k0:    call    KGET                    ; the next key from the queue that is a command
        cp      0FFh
        jr      z,.none
        cp      K_LEFT                  ; an arrow press from the queue (typed while the
        jr      c,.k3                   ; program was busy, e.g. in ENG_INIT): a cursor step
        cp      K_RIGHT + 1
        jr      nc,.k3
        sub     K_LEFT
        ld      b,a
        ld      a,10h
        jr      z,.a1
.a0:    add     a,a
        djnz    .a0
.a1:    ld      hl,ARRSKP
        ld      c,a
        and     (hl)
        jr      z,.a2
        ld      a,c                     ; already moved by the held-key path: once only
        cpl
        and     (hl)
        ld      (hl),a
        jr      .k0
.a2:    ld      a,c                     ; row 8 bits 4-7 (left up down right) -> 4 1 2 8
        rlca
        rlca
        rlca
        rlca
        ld      hl,ARRDIR - 1
.a3:    inc     hl
        rra
        jr      nc,.a3
        ld      a,(hl)
        call    CURMOVE
        ld      a,EV_MOVED
        ret
.k3:    ld      (POLLK),a
        ld      hl,KLIST
        ld      b,a
.k1:    ld      a,(hl)
        inc     hl
        cp      0FFh
        jr      z,.k0
        cp      b
        jr      nz,.k1
        IF AVGLV
        ld      a,(KGSH)                ; SHIFT as it was when the key went down
        rra
        ld      c,0
        jr      c,.k2
        ELSE
        ld      a,K_SHIFT
        call    KDOWN
        ld      c,0
        jr      z,.k2
        ENDIF
        inc     c
.k2:    ld      a,(POLLK)
        ld      b,a
        ld      a,EV_KEY
        ret
.none:  xor     a
        ret
POLLK:  DB      0
ARRSKP: DB      0               ; arrows (row 8 bits 4-7) whose queued press the held path used
ARRDIR: DB      4, 1, 2, 8      ; left, up, down, right as DIRS bits
SELSRC: DB      0               ; 1: this EV_SEL is a mouse press
JUSTSEL:
        DB      0               ; 1: the press picked the piece up (its release keeps it)

; DIRS: A = directions held: arrows, joystick port 2, joystick port 1 without a mouse
;   Clobbers: AF, BC, DE.
DIRS:   ld      a,1                     ; port 2 first: the joystick's usual place
        call    JOYRD
        ld      b,a
        ld      a,(MOUSE)               ; with a mouse in port 1 that port's lines are the
        or      a                       ; mouse's nibbles, not directions
        jr      nz,.d1
        push    bc
        xor     a
        call    JOYRD
        pop     bc
        or      b
        ld      b,a
.d1:    ld      a,b
        ld      (JOYP),a
        and     0Fh                     ; bits 0-3 directions; bits 4-5 the triggers stay in JOYP
        ld      e,a
        ld      a,(KEYNOW+8)            ; row 8: bit 4 left, 5 up, 6 down, 7 right (0 = pressed)
        cpl
        ld      d,0
        bit     5,a                     ; the matrix order (left up down right) is re-sorted to
        jr      z,.a1
        set     0,d
.a1:    bit     6,a
        jr      z,.a2
        set     1,d
.a2:    bit     4,a
        jr      z,.a3
        set     2,d
.a3:    bit     7,a
        jr      z,.a4
        set     3,d                     ; the joystick's (up down left right), so both OR
.a4:    ld      a,d
        or      e
        ret

; CURMOVE: move the cursor by direction bits A (screen directions), show it
;   Clobbers: AF, BC, D.
CURMOVE:
        ld      b,a
        ld      a,(CURV)
        or      a
        jr      nz,.c0
        ld      a,1                     ; the first press only shows the cursor
        ld      (CURV),a
        ret
.c0:    ld      a,(FLIP)                ; with the board turned, screen up = rank down
        or      a
        jr      z,.c1
        ld      a,b
        and     0F0h
        ld      c,a
        ld      a,b
        rrca                            ; swap up/down and left/right
        and     55h                     ; odd bits (up, left) move to the even (down, right) ...
        ld      d,a
        ld      a,b
        add     a,a
        and     0AAh                    ; ... and even to odd: a 180-degree turn of the board
        or      d
        and     0Fh
        ld      b,a
.c1:    ld      a,(CURSQ)
        bit     0,b                     ; up: rank + 1
        jr      z,.c2
        cp      56                      ; the cursor stops at the edge rather than wrapping:
        jr      nc,.c2                  ; a wrap would jump across the board unexpectedly
        add     a,8
.c2:    bit     1,b
        jr      z,.c3
        cp      8
        jr      c,.c3
        sub     8
.c3:    ld      c,a
        bit     2,b                     ; left: file - 1
        jr      z,.c4
        and     7
        jr      z,.c4
        dec     c
.c4:    ld      a,c
        bit     3,b
        jr      z,.c5
        and     7
        cp      7
        jr      z,.c5
        inc     c
.c5:    ld      a,c
        ld      (CURSQ),a
        ret

;------------------------------------------------------------------------------
; MSPOLL: the mouse. Out: A = an event (EV_SEL, EV_DROP, EV_UP, EV_CANCEL,
; EV_MOVED, EV_MENU) or 0, B = its square.
; The release (18 Dec 2026, 2026.3 revision 5, calcsim #4412): up to r4 the square
; pressed on was kept in B across PT2SQ, which returns its column there, so a
; release was taken for a click wherever the square's number equalled its file,
; that is anywhere on rank 1. A drag onto rank 1 never dropped (White's
; castling by drag, reported from a turbo R with a PS/2 mouse adapter and with
; an original MSX mouse); elsewhere a click's release came as a drop onto the
; same square. The release square is now compared with MSDOWN in memory.
;   Clobbers: AF, BC, DE, HL.
;------------------------------------------------------------------------------
MSPOLL: call    MSREAD                  ; D = -dx, E = -dy, A = buttons
        ld      c,a
        di                              ; + the presses the interrupt saw since the last poll
        ld      a,(MSLAT)
        ld      b,a
        xor     a                       ; read and clear under DI: the interrupt sets it
        ld      (MSLAT),a
        ei
        ld      a,b
        rrca
        rrca
        rrca
        rrca
        and     3                       ; MSLAT bits 4-5 -> buttons bits 0-1
        or      c
        ld      c,a
        ld      a,d
        and     e                       ; both offsets FFh and no button: an empty port
        inc     a                       ; FF FF: no mouse (the joystick lines idle high)
        jr      nz,.there
        ld      a,c
        or      a
        jr      nz,.there
        ld      a,(NOMS)
        inc     a
        jr      z,.ab
        ld      (NOMS),a
.ab:    cp      8                       ; 8 such frames in a row before the mouse counts as gone,
        jr      c,.there2               ; so a still mouse is never mistaken for none
        ld      a,(MOUSE)
        or      a
        jr      z,.ret0
        xor     a                       ; the mouse went away
        ld      (MOUSE),a
        call    SPRHIDE
.ret0:  xor     a
        ret
.there2:
        xor     a
        ret
.there: xor     a
        ld      (NOMS),a
        ld      a,(MOUSE)
        or      a
        jr      nz,.m0
        inc     a
        ld      (MOUSE),a
        ld      (MSMOV),a
.m0:    ld      a,c
        ld      (MSBT),a
        ld      a,d                     ; one mouse count is 2 pixels across and 1 down: SCREEN
        or      e                       ; 7's pixels are half as wide, so the pointer moves at
        jr      z,.btn                  ; the same physical speed in both directions
        ld      a,d
        ld      l,a
        add     a,a
        sbc     a,a
        ld      h,a                     ; HL = D, sign-extended
        add     hl,hl
        ex      de,hl                   ; DE = 2 D; L = old E
        ld      a,l
        ld      hl,(MSX)
        or      a
        sbc     hl,de
        bit     7,h
        jr      z,.x1
        ld      hl,0
.x1:    push    af
        ld      de,510                  ; kept in 0-510 (the arrow is 2 pixels wide at least)
        or      a
        push    hl
        sbc     hl,de
        pop     hl
        jr      c,.x2
        ld      hl,510
.x2:    ld      (MSX),hl
        pop     af                      ; y -= (signed) E, kept in 0-211
        ld      e,a
        add     a,a
        sbc     a,a
        ld      d,a
        ld      a,(MSY)
        ld      l,a
        ld      h,0
        or      a
        sbc     hl,de
        bit     7,h
        jr      z,.y1
        ld      hl,0
.y1:    ld      a,h
        or      a
        jr      nz,.ymax
        ld      a,l
        cp      212
        jr      c,.y2
.ymax:  ld      a,211
.y2:    ld      (MSY),a
        ld      a,1
        ld      (MSMOV),a
.btn:   ld      a,(MSMOV)
        or      a
        jr      z,.b0
        xor     a
        ld      (MSMOV),a
        call    SPRPUT
        ld      a,(CURV)                ; the pointer hides the keyboard cursor
        or      a
        jr      z,.b0
        xor     a
        ld      (CURV),a
        ld      a,EV_MOVED
        ret
.b0:    ld      a,(MSBP)
        ld      b,a
        ld      a,(MSBT)
        ld      (MSBP),a
        ld      c,a
        ld      a,b
        cpl
        and     c                       ; new presses
        bit     1,a
        jr      z,.b1
        ld      a,EV_CANCEL
        ret
.b1:    bit     0,a
        jr      z,.b2
        ld      a,(MSY)                 ; on the menu bar?
        cp      L_MENUH
        jr      nc,.b11
        ld      hl,(MSX)
        srl     h                       ; B = x / 2: MNBAR's coordinates fit a byte
        rr      l
        ld      b,l
        ld      a,EV_MENU
        ret
.b11:   call    PT2SQ
        ld      (MSDOWN),a              ; MSDOWN: where the press began (a drag's source)
        cp      64
        jr      nc,.none
        ld      b,a
        ld      a,1
        ld      (SELSRC),a
        ld      a,EV_SEL
        ret
.b2:    ld      a,c                     ; released?
        cpl
        and     b
        bit     0,a
        jr      z,.none
        ld      a,(MSDOWN)
        cp      64
        jr      nc,.none
        call    PT2SQ                   ; (PT2SQ uses B and C for the column and the row)
        ld      b,a                     ; B = the square released on, for EV_UP and EV_DROP
        ld      hl,MSDOWN
        cp      (hl)                    ; released on the square it was pressed on: a click
        ld      (hl),0FFh
        ld      a,EV_UP
        ret     z
        ld      a,b                     ; released elsewhere on the board: a drag's drop
        inc     a                       ; (PT2SQ: 0FFh off the board)
        jr      z,.none
        ld      a,EV_DROP
        ret
.none:  xor     a
        ret

; PT2SQ: A = the square under the pointer, 0FFh off the board
;   Clobbers: AF, BC, DE, HL.
PT2SQ:  ld      hl,(MSX)
        ld      de,L_BX                 ; the column by subtraction: (x - L_BX) / L_SQW
        or      a
        sbc     hl,de
        jr      c,.off
        ld      de,L_SQW
        ld      b,0
.c:     or      a
        sbc     hl,de
        jr      c,.c1
        inc     b
        jr      .c
.c1:    ld      a,b
        cp      8
        jr      nc,.off
        ld      a,(MSY)
        sub     L_BY
        jr      c,.off
        ld      c,0
.r:     sub     L_SQH
        jr      c,.r1
        inc     c
        jr      .r
.r1:    ld      a,c
        cp      8
        jr      nc,.off
        ld      a,(FLIP)                ; B = column, C = row -> file, rank
        or      a
        jr      nz,.t
        ld      a,7
        sub     c
        ld      c,a
        jr      .sq
.t:     ld      a,7
        sub     b
        ld      b,a
.sq:    ld      a,c
        add     a,a
        add     a,a
        add     a,a
        or      b
        ret
.off:   ld      a,0FFh
        ret
