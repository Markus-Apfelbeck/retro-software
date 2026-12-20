;==============================================================================
; pages.asm - what takes the screen or the panel for a while: the title, the language, the board's picture, the keys,
; the levels, the statistics, the set-up of a position
;==============================================================================

; CENTRE: HL = a text centred on row B in colour E (the text mode). Clobbers AF, C, DE, HL; keeps B.
CENTRE: push    hl
        ld      c,81
.c1:    ld      a,(hl)
        or      a
        jr      z,.c2
        inc     hl
        dec     c
        jr      .c1
.c2:    pop     hl
        srl     c                       ; 1 + (80 - length) / 2
        jp      PRAT

; TITLE: the title page, in the 80-column text mode every one of these machines shows
TITLE:  ld      b,4
        ld      e,YELLOW
        ld      hl,T_T1
        call    CENTRE
        inc     b
        ld      e,WHITE
        ld      hl,T_T2
        ld      a,(PASOPIA)
        or      a
        jr      z,.t1
        ld      hl,T_T2P
.t1:    call    CENTRE
        ld      b,7
        ld      e,CYAN
        ld      hl,T_T3
        call    CENTRE
        ld      b,12
        ld      e,WHITE
        ld      hl,T_T4
        call    CENTRE
        inc     b
        ld      e,WHITE
        ld      hl,T_T5
        jp      CENTRE
T_T1:   DB      "CalcSim Chess", 0
T_T2:   DB      "for the Toshiba T100", 0
T_T2P:  DB      "for the Toshiba Pasopia PA7010", 0
T_T3:   DB      "Release ", VERSION, 0
T_T4:   DB      "(C) 2026 Markus Apfelbeck. MIT License.", 0
T_T5:   DB      "Inspired by and derived from MicroChess, (C) 1976 Peter Jennings.", 0
T_T6:   DB      "Engine: ", 0
T_L12:  DB      "1 English     2 Deutsch", 0
T_L3:   DB      "     3 ", 0C6h, 0CEh, 0DDh, 0BAh, 0DEh, 0       ; "Nihongo" in half-width katakana

; ASKLANG: the engine's name and the languages on the title page, then 1, 2 or (on a Pasopia) 3
ASKLANG:
        ld      hl,T_T6
        ld      de,MSGBUF
        call    STRCPY
        ld      hl,(ENAME)
        call    STRCPY
        xor     a
        ld      (de),a
        ld      hl,MSGBUF
        ld      b,8
        ld      e,CYAN
        call    CENTRE
        ld      de,MSGBUF
        ld      hl,T_L12
        call    STRCPY
        ld      a,(PASOPIA)
        or      a
        ld      hl,T_L3
        call    nz,STRCPY
        xor     a
        ld      (de),a
        ld      hl,MSGBUF
        ld      b,18
        ld      e,YELLOW
        call    CENTRE
; LANGKEY: a key 1, 2, 3 (RETURN and SPACE: 1) and that language's texts
LANGKEY:
        call    GETKEY
        cp      K_RET
        jr      z,.en
        cp      ' '
        jr      z,.en
        sub     '1'
        jr      c,LANGKEY
        ld      b,a
        ld      a,(PASOPIA)
        add     a,2
        cp      b
        jr      c,LANGKEY
        jr      z,LANGKEY
        ld      a,b
        jr      .set
.en:    xor     a
.set:   ld      hl,LANG
        cp      (hl)
        ret     z
        jp      LOADLANG

; LANGPAGE: T in the game
LANGPAGE:
        call    PAGEON
        ld      b,2
        ld      hl,T_P1
        call    .row
        ld      b,4
        ld      hl,T_P2
        call    .row
        ld      a,(PASOPIA)
        or      a
        ld      b,6
        ld      hl,T_L3 + 5
        call    nz,.row
        call    LANGKEY
        jp      DRAWPAN
.row:   ld      e,YELLOW
        jp      PROW
T_P1:   DB      "1 English", 0
T_P2:   DB      "2 Deutsch", 0
; PAGEON: the panel empty, the tick's clocks off it. Clobbers AF, BC, DE, HL.
PAGEON: xor     a
        ld      (CLKVIS),a
        jp      PCLEAR

; ASKPIC: which picture the board gets, asked on a page of the text mode; then the board's mode
ASKPIC: ld      a,VTEXT
        call    SETMODE
        ld      hl,.tab
.p1:    ld      a,(hl)
        or      a
        jr      z,.p2
        ld      b,a
        inc     hl
        ld      a,(hl)
        inc     hl
        ld      e,(hl)
        inc     hl
        push    hl
        call    STRA
        ld      c,6
        call    PRAT
        pop     hl
        jr      .p1
.p2:    call    GETKEY
        ld      b,VFINE
        cp      K_RET
        jr      z,.p3
        cp      '1'
        jr      z,.p3
        ld      b,VSTD
        cp      '2'
        jr      nz,.p2
.p3:    ld      a,b
        ld      (VPREF),a
        jp      SETMODE
.tab:   DB      4, S_P0, YELLOW, 8, S_P1, WHITE, 10, S_P2, WHITE
        DB      14, S_P3, CYAN, 15, S_P4, CYAN, 18, S_P5, WHITE, 0

; HELPPAGE: PF8, the keys, until any key
HELPPAGE:
        call    PAGEON
        ld      a,S_H0
        ld      b,0
.h1:    push    af
        push    bc
        ld      e,WHITE
        or      a
        sub     S_H0
        jr      nz,.h2
        ld      e,YELLOW
.h2:    add     a,S_H0
        call    PROWS
        pop     bc
        pop     af
        inc     a
        inc     b
        cp      S_H19 + 1
        jr      c,.h1
ANYKEY: ld      b,PANROWS - 1
        ld      e,CYAN
        ld      a,S_ANYKEY
        call    PROWS
        call    GETKEY
        jp      DRAWPAN

; STATPAGE: PF6, the statistics of the computer's searches
STATPAGE:
        call    PAGEON
        ld      b,0
        ld      e,YELLOW
        ld      a,S_STATS
        call    PROWS
        ld      hl,(STN)
        ld      a,S_STMOVES
        ld      b,2
        call    .num
        ld      hl,(STDEP)              ; the average depth, in tenths
        ld      (D32),hl
        ld      hl,0
        ld      (D32 + 2),hl
        call    .tenn
        ld      a,S_STDEPTH
        ld      b,3
        call    .dec
        ld      hl,(STNOD)              ; nodes / (ticks / 65)
        ld      (D32),hl
        ld      hl,(STNOD + 2)
        ld      (D32 + 2),hl
        ld      a,TPS
        call    MUL32
        ld      hl,(STTIK)
        ld      (E32),hl
        ld      hl,(STTIK + 2)
        ld      (E32 + 2),hl
        call    .div
        ld      a,S_STNPS
        ld      b,4
        call    .num
        ld      hl,(STLONG)
        ld      bc,TPS
        call    DIVS16
        ld      a,S_STLONG
        ld      b,5
        call    .num
        ld      hl,(STTIK)              ; the mean: ticks x 10 / (65 x searches): (ticks x 2 / 13) / searches
        ld      (D32),hl
        ld      hl,(STTIK + 2)
        ld      (D32 + 2),hl
        ld      a,2
        call    MUL32
        ld      hl,13
        ld      (E32),hl
        ld      hl,0
        ld      (E32 + 2),hl
        call    DIV32                   ; (D32 = the whole quotient)
        call    .byn
        ld      a,S_STMEAN
        ld      b,6
        call    .dec
        jp      ANYKEY
.tenn:  ld      a,10                    ; D32 x 10 / the searches
        call    MUL32
.byn:   ld      hl,(STN)
        ld      (E32),hl
        ld      hl,0
        ld      (E32 + 2),hl
.div:   call    DIV32                   ; (nothing searched yet: 0, not the divider's 65,535)
        ld      de,(STN)
        ld      a,d
        or      e
        ret     nz
        ld      hl,0
        ret
.num:   push    bc
        push    hl
        ld      de,MSGBUF
        call    STRACPY
        pop     hl
        call    NUM
        jr      .out
.dec:   push    bc                      ; HL tenths as "3.7"
        push    hl
        ld      de,MSGBUF
        call    STRACPY
        pop     hl
        ld      bc,10
        push    de                      ; (the place in the text: the division uses DE)
        call    DIVS16
        pop     de
        push    bc
        call    NUM
        pop     bc
        ld      a,'.'
        ld      (de),a
        inc     de
        ld      a,c
        add     a,'0'
        ld      (de),a
        inc     de
.out:   xor     a
        ld      (de),a
        pop     bc
        ld      hl,MSGBUF
        ld      e,WHITE
        jp      PROW
; DIVS16: HL / BC -> HL, the remainder in BC. Clobbers AF, DE.
DIVS16: ld      de,0
.d1:    or      a
        sbc     hl,bc
        jr      c,.d2
        inc     de
        jr      .d1
.d2:    add     hl,bc
        ld      b,h
        ld      c,l
        ex      de,hl
        ret

; LEVPAGE: PF5, the levels: the arrows choose, RETURN takes, ESC leaves the old one
LEVPAGE:
        call    PAGEON
        ld      b,0
        ld      e,YELLOW
        ld      a,S_LEVELS
        call    PROWS
        ld      b,PANROWS - 1
        ld      e,CYAN
        ld      a,S_LEVKEY
        call    PROWS
        ld      a,(LEVEL)
        ld      (LEVSEL),a
        xor     a
.l1:    push    af
        call    .row
        pop     af
        inc     a
        cp      NLEV
        jr      c,.l1
.l2:    call    GETKEY
        cp      K_ESC
        jp      z,DRAWPAN
        cp      K_RET
        jr      z,.take
        cp      ' '
        jr      z,.take
        ld      b,-1
        cp      K_UP
        jr      z,.l3
        ld      b,1
        cp      K_DOWN
        jr      z,.l3
        cp      K_PF1 + 4               ; PF5 again: the next one
        jr      nz,.l2
.l3:    ld      a,(LEVSEL)
        ld      c,a
        add     a,b
        cp      NLEV
        jr      c,.l4
        ld      a,NLEV - 1              ; round the ends
        bit     7,b
        jr      nz,.l4
        xor     a
.l4:    ld      (LEVSEL),a
        push    af
        ld      a,c
        call    .row
        pop     af
        call    .row
        jr      .l2
.take:  ld      a,(COUNTD)              ; a countdown on either side of the change starts the clocks anew; otherwise they
        ld      c,a                     ; go on and only the average's accounts are emptied
        push    bc
        ld      a,(LEVSEL)
        ld      (LEVEL),a
        call    LEVTYPE
        pop     bc
        cp      L_T40
        jr      z,.t1
        cp      L_GAME
        jr      z,.t1
        dec     c
        jr      z,.t1
        call    RESETAVG
        jp      DRAWPAN
.t1:    call    RESETCLK
        jp      DRAWPAN
.row:   push    af                      ; level A in row A + 2, the chosen one marked
        call    LEVTXT
        pop     af
        ld      hl,LEVSEL
        cp      (hl)
        ld      e,WHITE
        jr      nz,.r1
        ld      e,YELLOW
.r1:    add     a,2
        ld      b,a
        ld      hl,MSGBUF
        ld      a,e
        cp      YELLOW
        jp      nz,PROW
        push    bc                      ; "> " before it
        ld      hl,MSGBUF + 30
        ld      de,MSGBUF + 32
        ld      bc,31
        lddr
        ld      hl,'>' + ' ' * 256
        ld      (MSGBUF),hl
        pop     bc
        ld      e,YELLOW
        ld      hl,MSGBUF
        jp      PROW

;------------------------------------------------------------------------------
; SETUP - S: a position set up on the board. The program's copy of the board is edited; the engine gets it as a FEN at
; the end, when it has one king a side, no pawn on the first or last rank and the side not to move not in check.
; Castling rights follow from kings and rooks on their home squares, as in the ZX edition; there is no e.p. square.
;------------------------------------------------------------------------------
SETUP:  ld      a,0FFh                  ; no clock runs meanwhile
        ld      (RUNSIDE),a
        call    MARKSOFF
        ld      a,0FFh
        ld      (CHKSQ),a
        ld      a,(USTM)
        ld      (EDSTM),a
        ld      a,28                    ; the cursor on e4
        ld      (CURSQ),a
        call    DRAWCHG
        call    PAGEON
        ld      b,0
        ld      e,YELLOW
        ld      a,S_SETUP
        call    PROWS
        ld      a,S_SU1
        ld      b,2
.s1:    push    af
        push    bc
        ld      e,WHITE
        call    PROWS
        pop     bc
        pop     af
        inc     a
        inc     b
        cp      S_SU9 + 1
        jr      c,.s1
.side:  ld      a,(EDSTM)               ; who will move
        or      a
        ld      a,S_WMOVE
        jr      z,.s2
        ld      a,S_BMOVE
.s2:    ld      e,YELLOW
        ld      b,P_STAT
        call    PROWS
.key:   call    GETKEY
        cp      K_UP + 1
        jr      nc,.k1
        call    CURSOR
        jr      .key
.k1:    cp      K_ESC
        jp      z,.esc
        cp      K_RET
        jp      z,.done
        ld      c,0
        cp      ' '
        jr      z,.put
        cp      K_DEL
        jr      z,.put
        ld      b,a
        cp      'x'
        jr      z,.other
        cp      'X'
        jr      z,.other
        and     0DFh                    ; (letters: upper case)
        cp      'C'
        jr      z,.clear
        cp      'I'
        jr      z,.init
        ld      hl,T_SETP               ; "PNK-BRQ", the type is the place + 1
        ld      c,1
.k2:    cp      (hl)
        jr      z,.k3
        inc     hl
        inc     c
        bit     3,c
        jr      z,.k2
        jr      .key
.k3:    bit     5,b                     ; SHIFT (upper case): Black
        jr      nz,.put
        set     3,c
.put:   ld      a,(CURSQ)
        ld      hl,UBRD
        call    ADDA
        ld      (hl),c
        ld      a,(CURSQ)
        call    DRAWSQ
        jr      .key
.other: ld      a,(EDSTM)
        xor     8
        ld      (EDSTM),a
        jr      .side
.clear: ld      hl,UBRD
        ld      de,UBRD + 1
        ld      bc,63
        ld      (hl),0
        ldir
.draw:  call    DRAWCHG
        jr      .key
.init:  ld      hl,T_HOME               ; the starting position
        ld      de,UBRD
        ld      bc,8
        ldir
        ld      hl,UBRD + 8
        ld      a,1
        call    .row
        xor     a
        ld      b,32
        call    .rown
        ld      a,9
        call    .row
        ex      de,hl
        ld      hl,T_HOME
        ld      b,8
.i1:    ld      a,(hl)
        or      8
        ld      (de),a
        inc     hl
        inc     de
        djnz    .i1
        jr      .draw
.row:   ld      b,8
.rown:  ld      (hl),a
        inc     hl
        djnz    .rown
        ret
; ESC: the game's position again, whatever the engine was given in between
.esc:   call    REBUILD
        call    NAVEND
        ret
.done:  call    EDCHECK
        jr      nc,.ok
        ld      e,RED
        ld      a,S_BADPOS
        ld      b,P_STAT + 1
        call    PROWS
        ld      hl,0F010h
        call    BEEP
        jp      .key
.ok:    ld      hl,FENBUF               ; the record starts here
        ld      de,STFEN
        ld      bc,96
        ldir
        ld      a,(EDSTM)
        ld      (STARTST),a
        ld      hl,0
        ld      (NPL),hl
        ld      (NMAX),hl
        ld      a,(EDSTM)               ; the user plays the side to move
        xor     8
        ld      (ENGSIDE),a
        call    STCLR
        call    RESETCLK
        jp      FRESH
T_SETP: DB      "PNK-BRQ"
T_HOME: DB      6, 2, 5, 7, 3, 5, 2, 6

; EDCHECK: the edited board, EDSTM to move, into the engine (and FENBUF). CY = not a legal position.
; Clobbers all registers.
EDCHECK:
        ld      hl,UBRD                 ; one king a side, no pawn on rank 1 or 8
        ld      bc,0
        ld      e,0
.k1:    ld      a,(hl)
        and     7
        cp      3
        jr      nz,.k3
        bit     3,(hl)
        jr      nz,.k2
        inc     b
        jr      .k4
.k2:    inc     c
        jr      .k4
.k3:    cp      1
        jr      nz,.k4
        ld      a,e
        sub     8
        cp      48
        jr      nc,.bad
.k4:    inc     hl
        inc     e
        bit     6,e
        jr      z,.k1
        dec     b
        jr      nz,.bad
        dec     c
        jr      nz,.bad
        ld      a,(EDSTM)               ; the side not to move may not stand in check: asked with it to move
        xor     8
        call    .set
        jr      c,.bad
        call    A_STATE
        and     ST_CHECK
        jr      nz,.bad
        ld      a,(EDSTM)
.set:   call    MKFEN
        ld      hl,FENBUF
        jp      A_SETFEN
.bad:   scf
        ret

; REBUILD: the engine's position from the record: STFEN (or the start position) and the first NPL plies. CY = a ply was
; refused (a damaged record). Clobbers all registers.
REBUILD:
        ld      hl,STFEN
        ld      a,(hl)
        or      a
        jr      nz,.r1
        call    A_NEW
        jr      .r2
.r1:    call    A_SETFEN
        ret     c
.r2:    ld      hl,0
.r3:    ld      de,(NPL)
        or      a
        sbc     hl,de
        add     hl,de
        ret     z                       ; (NC: equal)
        push    hl
        ld      de,RECF
        add     hl,de
        ld      a,(hl)
        and     77h
        ld      b,a
        ld      de,RECT - RECF
        add     hl,de
        ld      a,(hl)
        and     77h
        ld      c,a
        add     hl,de
        ld      a,(hl)
        and     7
        ld      d,a
        call    A_PLAY
        pop     hl
        ret     c
        inc     hl
        jr      .r3

; MKFEN: the program's board with A to move as a FEN in FENBUF (castling rights from the home squares, no e.p. square,
; clocks 0 1). Clobbers all registers.
MKFEN:  ld      (MVI),a
        ld      de,FENBUF
        ld      c,56                    ; rank 8 first
.r1:    ld      b,8
        ld      l,0                     ; L = empty squares in a row
.f1:    push    hl
        ld      a,c
        ld      hl,UBRD
        call    ADDA
        ld      a,(hl)
        pop     hl
        or      a
        jr      nz,.f2
        inc     l
        jr      .f4
.f2:    call    .empt
        push    hl
        push    af
        and     7
        ld      hl,T_FENP
        call    ADDA
        pop     af
        and     8
        rlca
        rlca                            ; Black: lower case
        or      (hl)
        pop     hl
        ld      (de),a
        inc     de
.f4:    inc     c
        djnz    .f1
        call    .empt
        ld      a,c
        sub     16
        ld      c,a
        jr      c,.r2
        ld      a,'/'
        ld      (de),a
        inc     de
        jr      .r1
.empt:  push    af                      ; the empty squares counted in L, if any
        ld      a,l
        or      a
        jr      z,.e1
        add     a,'0'
        ld      (de),a
        inc     de
        ld      l,0
.e1:    pop     af
        ret
.r2:    ld      a,' '
        ld      (de),a
        inc     de
        ld      a,(MVI)
        or      a
        ld      a,'w'
        jr      z,.s1
        ld      a,'b'
.s1:    ld      (de),a
        inc     de
        ld      a,' '
        ld      (de),a
        inc     de
        ld      hl,.cas
        ld      b,0                     ; B = rights written
.c1:    ld      a,(hl)                  ; the king's square and code, the rook's, the letter
        inc     a
        jr      z,.c4
        call    .on
        jr      nz,.c2
        call    .on
        jr      nz,.c3
        ld      a,(hl)
        ld      (de),a
        inc     de
        inc     b
        inc     hl
        jr      .c1
.c2:    inc     hl
        inc     hl
.c3:    inc     hl
        jr      .c1
.c4:    ld      a,b
        or      a
        jr      nz,.c5
        ld      a,'-'
        ld      (de),a
        inc     de
.c5:    ld      hl,T_FENEND
        call    STRCPY
        xor     a
        ld      (de),a
        ret
.on:    ld      a,(hl)                  ; Z = the square (HL) holds the piece (HL + 1); HL + 2
        push    hl
        ld      hl,UBRD
        call    ADDA
        ld      a,(hl)
        pop     hl
        inc     hl
        cp      (hl)
        inc     hl
        ret
.cas:   DB      4, 3, 7, 6, 'K', 4, 3, 0, 6, 'Q', 60, 11, 63, 14, 'k', 60, 11, 56, 14, 'q', 0FFh
T_FENP: DB      "-PNK-BRQ"
T_FENEND: DB    " - 0 1", 0
