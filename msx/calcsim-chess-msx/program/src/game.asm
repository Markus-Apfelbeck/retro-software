;==============================================================================
; game.asm - the game: the main loop, moves, the computer's turn, notation
;
; Purpose. The main loop waits for the frame (HALT), reads the input and acts.
; When the computer is to move, it searches, and nothing else runs then
; ("strength before comfort", main.asm). Every played move goes through
; DOMOVE, which writes its notation and the game record; take-back and
; forward replay the record from the start (REPLAY), so the engine needs no
; undo history for the game and a take-back can never leave engine and
; screen out of step.
;
; Notation. Moves are shown in figurine algebraic notation (SAN with piece
; figurines instead of letters, so the move list reads the same in every
; language): the piece, the disambiguation by file or rank only when another
; piece of the same kind reaches the target (SANAMB), x for a capture, the
; promotion, + or # from the engine's state after the move [1].
;
; Levels. 1, 2, 5, 10, 30 or 60 seconds a move (F5 or the Level menu; the
; game starts at level 3, 5 s). The computer's clock is charged with the
; ticks the engine reports, the player's runs once per second outside the
; search. On the NMS 8245 (PAL, Z80) the 5-second reply to 1.e4 searched
; 1,792 nodes with the first engine (10-11 Dec 2026) and 1,280 with the LEO
; III engine, which spends more time per node and needs fewer nodes.
;
; [1] S. J. Edwards, "Portable Game Notation Specification and Implementation
;     Guide", 1994, section 8.2.3 (SAN).
;==============================================================================

; seconds per move of levels 1-6 (index 0 is the stub player)
LEVSEC: DB      0, 1, 2, 5, 10, 30, 60

;------------------------------------------------------------------------------
; GAMEINI - the interface's state at start (computer plays Black, cursor on
; e2, pointer in the middle), then NEWGAME. NEWGAME - a new game: the engine's
; start position, the record, the clocks and the marks cleared.
;   Clobbers: all registers (engine calls).
;------------------------------------------------------------------------------
GAMEINI:
        ld      a,0FFh
        ld      (SELSQ),a
        ld      (LASTF),a
        ld      (LASTT),a
        ld      (HINTF),a
        ld      (HINTT),a
        ld      (CHKSQ),a
        ld      (MSDOWN),a
        ld      a,8                     ; the computer plays Black
        ld      (COMPS),a
        ld      a,12                    ; cursor on e2
        ld      (CURSQ),a
        ld      hl,256
        ld      (MSX),hl
        ld      a,100
        ld      (MSY),a
NEWGAME:
        call    ENG_NEW
        ld      hl,0
        ld      (GPLY),hl
        ld      (GTOP),hl
        ld      (CLKW),hl
        ld      (CLKB),hl
        xor     a
        ld      (OVER),a
        ld      (PAUSE),a
        ld      (CLKF),a
        ld      (THDEP),a
        ld      (STATSV),a
        ld      (SCDONE),a
        call    STCLR
        call    CLRMARK
        ld      a,0FFh
        ld      (LASTF),a
        ld      (LASTT),a
        ld      (CHKSQ),a
        ld      a,S_YOURMOVE
        ld      (STATID),a
        ret

; CLRMARK: no selection, no dots, no hint
;   Clobbers: A, B, HL.
CLRMARK:
        ld      a,0FFh
        ld      (SELSQ),a
        ld      (HINTF),a
        ld      (HINTT),a
        ld      hl,DOTS
        ld      b,64
.c:     ld      (hl),0
        inc     hl
        djnz    .c
        ret

;------------------------------------------------------------------------------
; MAINLP - the main loop, never left: one frame (HALT), the clock, the input,
; the dragged piece, the event; the computer's move when it is its turn; at
; the game's end the score file once (save.asm).
;   Clobbers: all registers (outside code is called).
;------------------------------------------------------------------------------
MAINLP: halt                            ; one frame
        call    CLOCKT
        call    POLL
        IFNDEF  NODRAG
        call    DRAG                    ; the piece under the pointer (glide.asm)
        ENDIF
        call    EVENT
        ld      a,(OVER)
        or      a
        jr      nz,.over
        ld      a,(PAUSE)
        or      a
        jr      nz,MAINLP
        ld      a,(COMPS)
        ld      b,a
        ld      a,(E_STM)
        cp      b
        call    z,COMPMV
        jr      MAINLP
.over:  ld      a,(SCDONE)              ; the game's end: its score file, once (save.asm)
        or      a
        call    z,SCSAVE
        jr      MAINLP

; CLOCKT: the clock of the side to move, once per second (not during a search)
;   Clobbers: AF, BC, DE, HL, IX, IY, AF'.
CLOCKT: ld      a,(OVER)
        or      a
        ret     nz
        ld      a,(PAUSE)
        or      a
        ret     nz
        ld      a,(HZ)
        ld      b,a
        ld      a,(CLKF)
        inc     a
        cp      b
        jr      c,.c1
        xor     a
.c1:    ld      (CLKF),a
        ret     nz
        ld      a,(E_STM)
        or      a
        ld      hl,CLKW
        jr      z,.c2
        ld      hl,CLKB
.c2:    ld      e,(hl)
        inc     hl
        ld      d,(hl)
        inc     de
        ld      (hl),d
        dec     hl
        ld      (hl),e
        ld      a,(DRAGON)              ; a dragged piece over the clock: lifted for the
        or      a                       ; drawing, so its save-under holds the new digits
        ld      a,(E_STM)
        jp      z,DRAWCLK
        call    GLREST
        ld      a,(E_STM)
        call    DRAWCLK
        jp      GLPUT

;------------------------------------------------------------------------------
; EVENT: act on the event A (B = square / key, C = shift)
;   Clobbers: all registers (outside code is called).
;------------------------------------------------------------------------------
EVENT:  or      a
        ret     z
        cp      EV_MOVED
        jp      z,REFRESH
        cp      EV_CANCEL
        jr      nz,.e1
        call    CLRMARK
        jp      REFRESH
.e1:    cp      EV_SEL
        jp      z,SELECT
        cp      EV_DROP
        jp      z,DROP
        cp      EV_UP
        jr      nz,.e2
        ld      a,(JUSTSEL)             ; a click on the selected piece puts it back
        or      a
        ld      a,0
        ld      (JUSTSEL),a
        ret     nz
        ld      a,(SELSQ)
        cp      b
        ret     nz
        call    CLRMARK
        jp      REFRESH
.e2:
        cp      EV_MENU
        jr      nz,.e3
        call    MNBAR                   ; the pull-down menu under the pointer
        cp      0FFh
        ret     z
        ld      b,0
        jp      MENU
.e3:
        ; EV_KEY
        ld      a,b
        cp      K_F1
        jr      nz,.k2
        bit     0,c
        jr      z,.f1
        ld      a,(STATSV)              ; F6: statistics <-> move list
        xor     1
        ld      (STATSV),a
        jp      DRAWMVS
.f1:    ld      a,(E_STM)               ; F1: the computer plays the side to move
        ld      (COMPS),a
        xor     a
        ld      (PAUSE),a
        jp      CLRDRAW
.k2:    cp      K_F2
        jr      nz,.k3
        bit     0,c
        jr      nz,.new                 ; F7: new game
        jp      NEXTLNG                 ; F2: next language
.new:   call    NEWGAME
        jp      FULLDRW
.k3:    cp      K_F3
        jr      nz,.k4
        bit     0,c
        jp      nz,HELP                 ; F8: help
        ld      a,(FLIP)                ; F3: turn the board
        xor     1
        ld      (FLIP),a
        call    UNDRAWN
        call    LABELS
        jp      REFRESH
.k4:    cp      K_F4
        jr      nz,.k5
        bit     0,c
        jr      z,.snd
        ld      a,0FFh                  ; F9: two players
        ld      (COMPS),a
        jp      DRAWINFO
.snd:   ld      a,(SOUND)               ; F4: sound on / off
        xor     1
        ld      (SOUND),a
        jp      DRAWINFO
.k5:    cp      K_F5
        jr      nz,.k6
        bit     0,c
        jr      nz,.cpu
        ld      a,(LEVEL)               ; F5: next level
        inc     a
        cp      7
        jr      c,.l1
        ld      a,1
.l1:    ld      (LEVEL),a
        jp      DRAWINFO
.cpu:   ld      a,(CPUM)                ; F10: turbo R CPU Z80 <-> R800
        cp      0FFh
        ret     z
        or      a
        ld      a,1
        jr      z,.cp1
        xor     a
.cp1:   call    CPUSET
        jp      DRAWINFO
.k6:    cp      K_SLASH
        jp      z,HINT
        cp      K_MINUS
        jp      z,BACK
        cp      K_BS
        jp      z,BACK
        cp      K_EQU
        jp      z,FORWARD
        cp      K_SEMI
        jr      nz,.k7
        bit     0,c
        jp      nz,FORWARD
        ret
.k7:    cp      K_RET
        jr      nz,.k8
        ld      a,(HINTF)
        cp      64
        jp      c,PLAYHNT
        jr      .curs
.k8:    cp      K_SPACE
        jr      nz,.k9
.curs:  ld      a,(CURV)
        or      a
        jr      nz,.cs
        inc     a
        ld      (CURV),a
        jp      REFRESH
.cs:    ld      a,(CURSQ)
        ld      b,a
        jp      SELECT
.k9:    cp      K_ESC
        ret     nz
        ld      a,(SELSQ)               ; ESC: a selection or a hint goes away,
        cp      64
        jr      c,.esc
        ld      a,(HINTF)
        cp      64
        jr      c,.esc
        xor     a                       ; else the Game menu opens
        ld      b,1
        jp      MENU
.esc:   call    CLRMARK
        jp      CLRDRAW

; CLRDRAW: status back to normal, board and panel refreshed
;   Clobbers: AF, BC, DE, HL, IX, IY.
CLRDRAW:
        call    SETSTAT
        call    REFRESH
        call    DRAWSTAT
        jp      DRAWINFO

;------------------------------------------------------------------------------
; SELECT (B = square): pick a piece, put it down, or pick another
;   Clobbers: all registers (outside code is called).
;------------------------------------------------------------------------------
SELECT: ld      a,(OVER)
        or      a
        ret     nz
        ld      a,(COMPS)               ; not while it is the computer's move
        ld      c,a
        ld      a,(E_STM)
        cp      c
        ret     z
        ld      a,(HINTF)               ; a hint goes away
        cp      64
        jr      nc,.s0
        push    bc
        ld      a,0FFh
        ld      (HINTF),a
        ld      (HINTT),a
        call    SETSTAT
        call    DRAWSTAT
        pop     bc
.s0:    ld      a,(SELSQ)
        cp      64
        jr      nc,.pick
        cp      b
        jr      nz,.other
        ld      a,(SELSRC)              ; a mouse press: decided at the release (EV_UP)
        or      a
        ret     nz
        call    CLRMARK                 ; the same square again: put it back
        jp      REFRESH
.other: call    OWNPC                   ; another own piece: pick that one
        jr      z,.pick
        jp      TRYMV
.pick:  call    OWNPC
        ret     nz
        ld      a,b
        ld      (SELSQ),a
        ld      a,(SELSRC)
        ld      (JUSTSEL),a
        call    SETDOTS
        call    CLICK
        jp      REFRESH

; DROP (B = square): the end of a drag
;   Clobbers: all registers (outside code is called).
DROP:   ld      a,(SELSQ)
        cp      64
        ret     nc
        cp      b
        ret     z
        jp      TRYMV

; OWNPC: Z if square B holds a piece of the side to move
;   Clobbers: AF, C, HL.
OWNPC:  ld      a,b
        call    SQ88
        ld      l,a
        ld      h,HIGH E_BRD
        ld      a,(hl)
        or      a
        jr      z,.no
        and     8
        ld      c,a
        ld      a,(E_STM)
        cp      c
        ret
.no:    or      1
        ret

; SETDOTS: DOTS = the legal targets of SELSQ
;   Clobbers: all registers (outside code is called).
SETDOTS:
        ld      hl,DOTS
        ld      b,64
.c:     ld      (hl),0
        inc     hl
        djnz    .c
        ld      a,(SELSQ)
        call    SQ88
        ld      (SDF),a
        call    ENG_LEGAL
.l:     ld      a,b
        or      c
        ret     z
        ld      a,(SDF)
        cp      (hl)
        jr      nz,.n
        inc     hl
        ld      a,(hl)
        dec     hl
        call    SQ64
        push    hl
        ld      hl,DOTS
        add     a,l
        ld      l,a
        jr      nc,.d
        inc     h
.d:     ld      (hl),1
        pop     hl
.n:     inc     hl
        inc     hl
        inc     hl
        inc     hl
        dec     bc
        jr      .l
SDF:    DB      0

; TRYMV: the selected piece to square B, if legal (a promotion becomes a queen)
;   Clobbers: all registers (outside code is called).
TRYMV:  ld      a,b
        call    SQ88
        ld      c,a
        ld      a,(SELSQ)
        call    SQ88
        ld      b,a
        ld      d,0
        call    ISPROM                  ; a pawn to the last rank: which piece?
        jr      nz,.find
        push    bc
        call    PROMSEL
        pop     bc
        ld      d,a
        or      a
        jr      nz,.find
        call    CLRMARK                 ; ESC: no move
        call    SETSTAT
        call    DRAWSTAT
        jp      REFRESH
.find:  call    ENG_FIND
        jr      z,.ok
        call    CLRMARK
        call    BEEP
        ld      a,S_ILLEGAL
        ld      (STATID),a
        call    DRAWSTAT
        ld      a,S_YOURMOVE            ; the next status draw shows the normal line
        ld      (STATID),a
        jp      REFRESH
.ok:    xor     a
        ld      (PAUSE),a
        call    DOMOVE
        jp      AFTERMV

;------------------------------------------------------------------------------
; DOMOVE: play legal-list entry HL as the next game move: SAN, record, engine,
; state. DOQUIET does the same during a replay (no sound, redo kept).
;------------------------------------------------------------------------------
DOMOVE: ld      a,1
        jr      DOM0
DOQUIET:
        xor     a
DOM0:   ld      (DOLOUD),a
        push    hl
        call    SANPRE                  ; the SAN before the move
        pop     hl
        ld      a,(hl)                  ; the record
        ld      (DMV),a
        inc     hl
        ld      a,(hl)
        ld      (DMV+1),a
        inc     hl
        ld      a,(hl)
        ld      (DMV+2),a
        dec     hl
        dec     hl
        push    hl
        ld      hl,(GPLY)
        ld      d,h
        ld      e,l
        add     hl,hl
        add     hl,de
        ld      de,GMREC
        add     hl,de
        ex      de,hl
        ld      hl,DMV
        ld      bc,3
        ldir
        pop     hl
        call    ENG_PLAY
        call    ENG_STATE
        ld      (DSTATE),a
        call    SANPOST                 ; + or #
        ld      hl,(GPLY)
        inc     hl
        ld      (GPLY),hl
        ld      a,(DOLOUD)
        or      a
        jr      z,.q
        ld      (GTOP),hl               ; a new move: no redo
.q:     ld      a,(DMV)                 ; the last-move marks
        call    SQ64
        ld      (LASTF),a
        ld      a,(DMV+1)
        call    SQ64
        ld      (LASTT),a
        call    CLRMARK
        call    SETCHK
        ; the game's end
        ld      a,(DSTATE)
        ld      b,a
        xor     a
        bit     1,b
        jr      z,.g1
        ld      a,S_STALE
        bit     0,b
        jr      z,.g1
        ld      a,S_MATE
.g1:    or      a
        jr      nz,.g2
        bit     2,b
        jr      nz,.dr
        bit     3,b
        jr      z,.g2
.dr:    ld      a,S_DRAW
.g2:    ld      (OVER),a
        call    SETSTAT
        ld      a,(DOLOUD)
        or      a
        ret     z
        ld      c,3                     ; the cue (sys.asm CUE): 3 the game's end,
        ld      a,(OVER)                ; the game's end: the statistics block
        or      a
        jr      z,.g3
        ld      a,1
        ld      (STATSV),a
        jp      CUE
.g3:    ld      a,(DSTATE)              ; 2 check,
        dec     c
        rra
        jp      c,CUE
        dec     c                       ; 1 a capture,
        ld      a,(SCAP)
        or      a
        jp      nz,CUE
        dec     c                       ; 0 a move
        jp      CUE
DOLOUD: DB      0
DMV:    DS      3
DSTATE: DB      0

; SETCHK: CHKSQ = the square of the king in check, or 0FFh
;   Clobbers: AF, HL.
SETCHK: ld      a,0FFh
        ld      (CHKSQ),a
        ld      a,(DSTATE)
        rra
        ret     nc
        ld      a,(E_STM)               ; the king of the side to move: slot 0 or 16
        add     a,a
        ld      hl,E_PLIST
        add     a,l
        ld      l,a
        ld      a,(hl)
        call    SQ64
        ld      (CHKSQ),a
        ret

; SETSTAT: the status line for the state of play
;   Clobbers: AF.
SETSTAT:
        ld      a,(OVER)
        or      a
        jr      nz,.s
        ld      a,(CHKSQ)
        cp      64
        ld      a,S_CHECK
        jr      c,.s
        ld      a,S_YOURMOVE
.s:     ld      (STATID),a
        ret

; AFTERMV: the screen after a move
;   Clobbers: all registers (outside code is called).
AFTERMV:
        call    REFRESH
        call    DRAWMVS
        call    DRAWSTAT
        jp      DRAWCLKS

;------------------------------------------------------------------------------
; COMPMV: the computer's move
;   Clobbers: all registers (outside code is called).
;------------------------------------------------------------------------------
COMPMV: ld      a,S_THINKING
        ld      (STATID),a
        xor     a
        ld      (THDEP),a
        call    DRAWSTAT
        call    LVTICKS                 ; HL = ticks for the level
        call    ENG_THINK
        ld      hl,(RESB+R_TICKS)       ; time used: to the computer's clock
        ld      (TICKSL),hl
        ld      hl,(RESB+R_NODES)
        ld      (NODESL),hl
        ld      hl,(RESB+R_NODES+2)
        ld      (NODESL+2),hl
        call    ADDCLK
        call    STACC
        ld      a,(RESB+R_DEPTH)
        ld      (THDEP),a
        ld      a,(RESB+R_BEST)
        ld      b,a
        ld      a,(RESB+R_BEST+1)
        ld      c,a
        ld      a,(RESB+R_BEST+2)
        and     7
        ld      d,a
        call    ENG_FIND
        jr      z,.ok
        call    ENG_RANDOM              ; never expected: the stub keeps the game going
.ok:    push    hl                      ; the piece glides to its target first
        ld      a,(hl)
        call    SQ64
        ld      b,a
        inc     hl
        ld      a,(hl)
        call    SQ64
        ld      c,a
        dec     hl
        ld      l,(hl)
        ld      h,HIGH E_BRD
        ld      a,(hl)
        call    GLIDE
        pop     hl
        call    DOMOVE
        ld      hl,(GPLY)               ; the move's SAN for the status line
        dec     hl
        call    SANPTR
        ld      de,THMV
        call    STRCPY
        xor     a
        ld      (de),a
        ld      a,(OVER)
        or      a
        jr      nz,.st
        ld      a,(RESB+R_KIND)
        cp      1
        ld      a,S_BOOK
        jr      z,.st
        ld      a,S_YOURMOVE
.st:    ld      (STATID),a
        ld      a,(CHKSQ)
        cp      64
        jr      nc,.st2
        ld      a,(OVER)
        or      a
        jr      nz,.st2
        ld      a,S_CHECK
        ld      (STATID),a
.st2:   jp      AFTERMV

; LVTICKS: HL = seconds of the level x frames per second
;   Clobbers: AF, B, DE, HL.
LVTICKS:
        ld      a,(LEVEL)
        ld      hl,LEVSEC
        add     a,l
        ld      l,a
        jr      nc,.l1
        inc     h
.l1:    ld      a,(hl)
        ld      e,a
        ld      d,0
        ld      a,(HZ)
        ld      hl,0
        ld      b,a
.l2:    add     hl,de
        djnz    .l2
        ret

; ADDCLK: the search time (TICKSL) to the clock of the side to move (rounded)
;   Clobbers: AF, BC, DE, HL.
ADDCLK: ld      hl,(TICKSL)
        ld      a,(HZ)
        ld      e,a
        ld      d,0
        ld      bc,0
        srl     a                       ; round: + half a second
        add     a,l
        ld      l,a
        jr      nc,.a1
        inc     h
.a1:    or      a
        sbc     hl,de
        jr      c,.a2
        inc     bc
        jr      .a1
.a2:    ld      a,(E_STM)
        or      a
        ld      hl,(CLKW)
        jr      z,.a3
        ld      hl,(CLKB)
        add     hl,bc
        ld      (CLKB),hl
        ret
.a3:    add     hl,bc
        ld      (CLKW),hl
        ret

;------------------------------------------------------------------------------
; HINT: the engine's choice for the player, marked green; RETURN plays it
;   Clobbers: all registers (outside code is called).
;------------------------------------------------------------------------------
HINT:   ld      a,(OVER)
        or      a
        ret     nz
        ld      a,(COMPS)
        ld      b,a
        ld      a,(E_STM)
        cp      b
        ret     z
        call    CLRMARK
        ld      a,S_THINKING
        ld      (STATID),a
        xor     a                       ; no depth/move until the first iteration
        ld      (THDEP),a
        call    DRAWSTAT
        call    LVTICKS
        srl     h                       ; half the level's time
        rr      l
        call    ENG_THINK
        xor     a                       ; the hint's depth/move are not the last move's
        ld      (THDEP),a
        ld      a,(RESB+R_BEST)
        call    SQ64
        ld      (HINTF),a
        ld      a,(RESB+R_BEST+1)
        call    SQ64
        ld      (HINTT),a
        ld      a,(RESB+R_BEST+2)
        ld      (HINTG),a
        ld      a,S_HINTRET
        ld      (STATID),a
        call    DRAWSTAT
        jp      REFRESH

PLAYHNT:
        ld      a,(HINTF)
        call    SQ88
        ld      b,a
        ld      a,(HINTT)
        call    SQ88
        ld      c,a
        ld      a,(HINTG)
        and     7
        ld      d,a
        call    ENG_FIND
        ret     nz
        call    DOMOVE
        jp      AFTERMV

;------------------------------------------------------------------------------
; BACK / FORWARD: through the game record by replaying it
;   Clobbers: all registers (outside code is called).
;------------------------------------------------------------------------------
BACK:   ld      hl,(GPLY)
        ld      a,h
        or      l
        ret     z
        dec     hl
        ld      a,(COMPS)               ; against the computer: back to the player's move
        cp      0FFh
        jr      z,.b1
        ld      a,h
        or      l
        jr      z,.b1
        ld      a,l                     ; the side to move at ply n: n odd = Black
        and     1
        rlca
        rlca
        rlca
        ld      b,a
        ld      a,(COMPS)
        cp      b
        jr      nz,.b1
        dec     hl
.b1:    call    REPLAY
        xor     a
        ld      (PAUSE),a
        jp      FULLUPD
FORWARD:
        ld      hl,(GPLY)
        ld      de,(GTOP)
        or      a
        sbc     hl,de
        ret     nc                      ; nothing recorded ahead
        add     hl,de
        inc     hl
        call    REPLAY
        ld      a,1
        ld      (PAUSE),a               ; the computer waits until a move or F1
        jp      FULLUPD

; REPLAY: the game from the start to ply HL
;   Clobbers: all registers (outside code is called).
REPLAY: ld      (RPN),hl
        call    ENG_NEW
        ld      hl,0
        ld      (GPLY),hl
        xor     a
        ld      (STATSV),a              ; back to the move list
        ld      (OVER),a
        ld      a,0FFh
        ld      (LASTF),a
        ld      (LASTT),a
        ld      (CHKSQ),a
.r:     ld      hl,(GPLY)
        ld      de,(RPN)
        or      a
        sbc     hl,de
        jr      nc,.x
        add     hl,de
        ld      d,h
        ld      e,l
        add     hl,hl
        add     hl,de
        ld      de,GMREC
        add     hl,de
        ld      b,(hl)
        inc     hl
        ld      c,(hl)
        inc     hl
        ld      a,(hl)
        and     7
        ld      d,a
        call    ENG_FIND
        jr      nz,.x                   ; (a record that does not replay: stop there)
        call    DOQUIET
        jr      .r
.x:     call    CLRMARK
        jp      SETSTAT
RPN:    DW      0

; FULLUPD: board, moves, status and clocks after a jump in the game
;   Clobbers: all registers (outside code is called).
FULLUPD:
        call    REFRESH
        call    DRAWMVS
        call    DRAWSTAT
        jp      DRAWCLKS

;------------------------------------------------------------------------------
; SAN (figurine algebraic) into SANBUF, 8 bytes per ply
;------------------------------------------------------------------------------
; SANPTR: HL = SANBUF + 8 x HL
;   Clobbers: F, DE, HL.
SANPTR: add     hl,hl
        add     hl,hl
        add     hl,hl
        ld      de,SANBUF
        add     hl,de
        ret

; SANPRE: the SAN of legal-list entry HL (the list is the current one), without
; its check sign, at SANBUF[GPLY]
;   Clobbers: all registers (outside code is called).
SANPRE: ld      a,(hl)
        ld      (SF),a
        inc     hl
        ld      a,(hl)
        ld      (ST),a
        inc     hl
        ld      a,(hl)
        ld      (SG),a
        ld      a,(SF)
        ld      l,a
        ld      h,HIGH E_BRD
        ld      a,(hl)
        ld      (SP0),a                 ; the mover
        ld      a,(ST)
        ld      l,a
        ld      a,(hl)
        ld      (SCAP),a                ; the piece on the target (0: none)
        ld      a,(SG)
        and     80h                     ; en passant counts as a capture
        jr      z,.c0
        ld      (SCAP),a
.c0:    ld      hl,(GPLY)
        call    SANPTR
        ex      de,hl                   ; DE = output
        ld      a,(SG)
        bit     6,a
        jr      z,.nc
        ld      hl,SOO                  ; castling
        ld      a,(ST)
        and     7
        cp      6
        jr      z,.cs
        ld      hl,SOOO
.cs:    call    STRCPY
        jr      .end
.nc:    ld      a,(SP0)
        and     7
        cp      1
        jr      nz,.pc
        ld      a,(SCAP)                ; a pawn: "exd5", "e8=Q"
        or      a
        jr      z,.p1
        ld      a,(SF)
        call    .file
        ld      a,'x'
        ld      (de),a
        inc     de
.p1:    ld      a,(ST)
        call    .sq
        ld      a,(SG)
        and     7
        jr      z,.end
        ld      c,a
        ld      a,'='
        ld      (de),a
        inc     de
        ld      a,c
        call    .fig
        jr      .end
.pc:    call    .fig                    ; a piece: figurine, disambiguation, x, target
        push    de
        call    SANAMB                  ; A = bit 0 file needed, bit 1 rank needed
        pop     de
        bit     0,a
        jr      z,.a1
        push    af
        ld      a,(SF)
        call    .file
        pop     af
.a1:    bit     1,a
        jr      z,.a2
        ld      a,(SF)
        call    .rank
.a2:    ld      a,(SCAP)
        or      a
        jr      z,.a3
        ld      a,'x'
        ld      (de),a
        inc     de
.a3:    ld      a,(ST)
        call    .sq
.end:   xor     a
        ld      (de),a
        ld      (SANEND),de
        ret
.sq:    push    af
        call    .file
        pop     af
.rank:  rrca
        rrca
        rrca
        rrca
        and     7
        add     a,'1'
        ld      (de),a
        inc     de
        ret
.file:  and     7
        add     a,'a'
        ld      (de),a
        inc     de
        ret
.fig:   and     7                       ; figurine of engine type A
        ld      hl,FIGTAB
        add     a,l
        ld      l,a
        jr      nc,.f1
        inc     h
.f1:    ld      a,(hl)
        or      a
        ret     z
        ld      (de),a
        inc     de
        ret
FIGTAB: DB      0, 0, 84h, 80h, 0, 83h, 82h, 81h
SOO:    DB      "O-O", 0
SOOO:   DB      "O-O-O", 0
SF:     DB      0
ST:     DB      0
SG:     DB      0
SP0:    DB      0
SCAP:   DB      0
SANEND: DW      0

; SANAMB: another piece of the same kind can reach the target too?
; A = bit 0 the file is needed, bit 1 the rank
;   Clobbers: all registers (outside code is called).
SANAMB: call    ENG_LEGAL
        ld      d,0                     ; D bit 7: ambiguous, bit 0 same file seen, bit 1 same rank seen
.l:     ld      a,b
        or      c
        jr      z,.x
        ld      a,(ST)
        inc     hl
        cp      (hl)
        dec     hl
        jr      nz,.n
        ld      a,(SF)
        cp      (hl)
        jr      z,.n
        push    hl
        ld      l,(hl)
        ld      h,HIGH E_BRD
        ld      a,(SP0)
        cp      (hl)
        ld      a,l
        pop     hl
        jr      nz,.n
        set     7,d
        ld      e,a                     ; E = the other from-square
        ld      a,(SF)
        xor     e
        and     07h
        jr      nz,.r
        set     0,d                     ; same file
.r:     ld      a,(SF)
        xor     e
        and     70h
        jr      nz,.n
        set     1,d                     ; same rank
.n:     inc     hl
        inc     hl
        inc     hl
        inc     hl
        dec     bc
        jr      .l
.x:     bit     7,d
        ld      a,0
        ret     z
        bit     0,d
        ld      a,1                     ; no other on this file: the file is enough
        ret     z
        bit     1,d
        ld      a,2                     ; same file but not same rank: the rank
        ret     z
        ld      a,3
        ret

; SANPOST: + or # after the SAN just written (DSTATE)
;   Clobbers: AF, C, HL.
SANPOST:
        ld      a,(DSTATE)
        rra
        ret     nc
        ld      c,'+'
        rra
        jr      nc,.p
        ld      c,'#'
.p:     ld      hl,(SANEND)
        ld      (hl),c
        inc     hl
        ld      (hl),0
        ret

; ISPROM: Z if the move B -> C (0x88) is a pawn reaching the last rank
;   Clobbers: AF, HL.
ISPROM: ld      l,b
        ld      h,HIGH E_BRD
        ld      a,(hl)
        and     7
        cp      1
        ret     nz
        ld      a,c
        and     70h
        ret     z                       ; rank 1
        cp      70h                     ; rank 8
        ret

; PROMSEL: A = the promotion type chosen (7 Q, 6 R, 5 B, 2 N; RETURN or a click: queen),
; 0 for ESC. German keyboards' letters: D T L S.
;   Clobbers: AF, BC, DE, HL, IX.
PROMSEL:
        ld      a,S_PROMO
        ld      (STATID),a
        call    DRAWSTAT
        call    KQFLUSH
        call    MSREAD                  ; the button that made the move may still be down
        and     1
        ld      (PRBP),a
.w:     halt
        call    MSREAD                  ; a new click: the queen
        and     1
        ld      hl,PRBP
        ld      b,(hl)
        ld      (hl),a
        ld      c,a
        ld      a,b
        cpl
        and     c
        ld      a,7
        jr      nz,.x
        call    KGET
        cp      0FFh
        jr      z,.w
        ld      b,a
        ld      a,7
        ld      c,a
        ld      a,b
        cp      K_RET                   ; RETURN: the queen
        ld      a,c
        jr      z,.x
        ld      a,b
        cp      K_ESC                   ; ESC: no move
        ld      a,0
        jr      z,.x
        ld      hl,PRKEYS
        ld      a,(LANG)
        cp      1
        jr      nz,.k
        ld      hl,PRKEYD
.k:     ld      a,(hl)
        inc     hl
        cp      0FFh
        jr      z,.w
        cp      b
        ld      a,(hl)
        inc     hl
        jr      nz,.k
.x:     push    af
        ld      a,S_YOURMOVE
        ld      (STATID),a
        pop     af
        ret
PRBP:   DB      0
; key, type pairs
PRKEYS: DB      4*8+6, 7,  4*8+7, 6,  2*8+7, 5,  4*8+3, 2,  0FFh        ; Q R B N
PRKEYD: DB      3*8+1, 7,  5*8+1, 6,  4*8+1, 5,  5*8+0, 2,  0FFh        ; D T L S
