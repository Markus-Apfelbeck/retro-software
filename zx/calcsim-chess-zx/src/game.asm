;==============================================================================
; game.asm - the board, the game record, the commands (main loop side only:
; nothing here runs in the IRQ, so these routines may use the variables freely)
;==============================================================================

;------------------------------------------------------------------------------
; Squares. The engine speaks 0x88 (rank x 16 + file); the program keeps the
; board as ENG_BOARD gives it, 64 bytes, a1 = 0, h8 = 63.
;------------------------------------------------------------------------------
; SQ64: A = 0x88 square -> 0-63. Clobbers B.
SQ64:   ld      b,a
        and     70h
        rrca
        ld      c,a                     ; (C clobbered too)
        ld      a,b
        and     7
        or      c
        ret
; SQ88: A = 0-63 -> 0x88. Clobbers B.
SQ88:   ld      b,a
        and     38h
        add     a,a
        ld      c,a
        ld      a,b
        and     7
        or      c
        ret
; SQTXT: A = 0-63 -> "e4" at DE, DE + 2. Clobbers AF.
SQTXT:  push    af
        and     7
        add     a,'a'
        ld      (de),a
        inc     de
        pop     af
        rrca
        rrca
        rrca
        and     7
        add     a,'1'
        ld      (de),a
        inc     de
        ret

;------------------------------------------------------------------------------
; SYNC - the program's copy of the position (ENG_BOARD) and the check mark
; (ENG_STATE). Out: A = ENG_STATE's bits. Clobbers all registers.
;------------------------------------------------------------------------------
SYNC:   ld      de,UBUF
        call    A_BOARD
        call    A_STATE
        push    af
        ld      a,0FFh
        ld      (CHKSQ),a
        pop     af
        push    af
        and     ST_CHECK
        jr      z,.s2
        ld      a,(USTM)                ; the side to move's king (code 3 or 11)
        or      3
        ld      hl,UBRD
        ld      b,64
.s1:    cp      (hl)
        jr      z,.s3
        inc     hl
        djnz    .s1
        jr      .s2
.s3:    ld      a,64
        sub     b
        ld      (CHKSQ),a
.s2:    pop     af
        ret

;------------------------------------------------------------------------------
; The board on the screen
;------------------------------------------------------------------------------
; DRAWBRD: all 64 squares and the coordinates. Clobbers all registers.
DRAWBRD:
        xor     a
.d1:    push    af
        call    DRAWSQ
        pop     af
        inc     a
        cp      64
        jr      c,.d1
        IF FAST
        ld      hl,COORDS
        bit     0,(hl)
        ret     nz                      ; they stand since the last CLS or turn of the board
        ld      (hl),1
        ENDIF
        IF FAST48
        ld      hl,COORDS               ; (A = 64)
        cp      (hl)
        ret     z                       ; they stand since the last CLS or turn of the board
        ld      (hl),a
        ENDIF
        ld      c,0                     ; the coordinates: ranks at column 0, files on row 18
.d2:    ld      a,(FLIP)                ; display row c shows rank 8 - c (flipped: rank 1 + c)
        or      a
        ld      a,'8'
        jr      z,.d3
        ld      a,'1'
        add     a,c
        jr      .d4
.d3:    sub     c
.d4:    push    bc
        ld      e,a                     ; the label
        ld      a,c
        add     a,a
        add     a,BRDROW
        ld      b,a
        ld      a,e
        ld      c,0
        call    PRCHAT
        ld      c,0
        ld      d,1
        ld      e,C_LABEL
        call    ATTR
        pop     bc
        push    bc                      ; the file letter of display column c
        ld      a,(FLIP)
        or      a
        ld      a,c
        jr      z,.d5
        ld      a,7
        sub     c
.d5:    add     a,'a'
        ld      e,a
        ld      a,c
        add     a,a
        add     a,BRDCOL
        ld      c,a
        ld      b,BRDROW + 16
        ld      a,e
        call    PRCHAT
        ld      d,1
        ld      e,C_LABEL
        call    ATTR
        pop     bc
        inc     c
        ld      a,c
        cp      8
        jr      c,.d2
        ret

        IF FAST48
; TURN: the board turned as A says; UNSHOW: nothing is known of the board on the screen. Keep A, C, DE.
TURN:   ld      (FLIP),a
UNSHOW: ld      hl,COORDS               ; SHOWN behind it
        ld      b,65
.u1:    ld      (hl),0
        inc     l
        djnz    .u1
        ret
        ENDIF

; DRAWSQ: A = square 0-63, drawn with its piece and its colour. Clobbers all registers.
DRAWSQ: ld      (DSQ),a
        ld      c,a                     ; C = the square
        and     7
        ld      e,a                     ; E = file
        ld      a,c
        rrca
        rrca
        rrca
        and     7
        ld      d,a                     ; D = rank
        IF FAST48
        ld      a,(FLIP)
        dec     a
        and     7                       ; 7: White at the bottom, row 7 - rank, column file; 0: Black, row rank, column 7 - file
        ld      c,a
        xor     d
        add     a,a
        add     a,BRDROW
        ld      b,a                     ; B, C: the square's top left cell
        ld      a,c
        xor     e
        xor     7
        add     a,a
        add     a,BRDCOL
        ld      c,a
        ELSE
        ld      a,(FLIP)
        or      a
        jr      nz,.f1
        ld      a,7                     ; White at the bottom: row 7 - rank, column file
        sub     d
        ld      b,a
        ld      c,e
        jr      .f2
.f1:    ld      b,d                     ; Black at the bottom: row rank, column 7 - file
        ld      a,7
        sub     e
        ld      c,a
.f2:    ld      a,b
        add     a,a
        add     a,BRDROW
        ld      b,a                     ; B, C: the square's top left cell
        ld      a,c
        add     a,a
        add     a,BRDCOL
        ld      c,a
        ENDIF
        ld      (DCELL),bc
        ld      a,d                     ; the colour: a1 (rank + file even) is dark
        add     a,e
        IF FAST48
        rrca
        sbc     a,a
        and     C_LIGHT - C_DARK
        add     a,C_DARK
        ELSE
        and     1
        ld      a,C_DARK
        jr      z,.c0
        ld      a,C_LIGHT
        ENDIF
.c0:    ld      e,a
        ld      a,(DSQ)                 ; the marks, the strongest last
        ld      hl,LASTFR
        cp      (hl)
        jr      z,.c1
        inc     hl
        cp      (hl)
        jr      nz,.c2
.c1:    ld      e,C_LAST
.c2:    ld      hl,CHKSQ
        cp      (hl)
        jr      nz,.c3
        ld      e,C_CHECK
.c3:
        IF FAST48
        ASSERT  SELSQ = CHKSQ - 1
        dec     hl
        ELSE
        ld      hl,SELSQ
        ENDIF
        cp      (hl)
        jr      nz,.c4
        ld      e,C_SEL
.c4:
        IF FAST48
        ASSERT  CURSQ = SELSQ - 1
        dec     hl
        ELSE
        ld      hl,CURSQ
        ENDIF
        cp      (hl)
        jr      nz,.c5
        ld      e,C_CURS
.c5:
        IF FAST
        call    SAMESQ                  ; as it stands on the screen already?
        ret     z
        ENDIF
        IF FAST48                       ; as it stands on the screen already? All colours of squares have ink 0, so colour x 2
        ld      hl,UBRD                 ;   leaves four bits for the piece
        add     a,l                     ; (A is the square still)
        ld      l,a
        ld      d,(hl)                  ; D = the piece
        dec     h                       ; HL = the square's byte in SHOWN
        add     a,LOW (SHOWN - UBRD)
        ld      l,a
        ld      a,e
        add     a,a
        or      d
        cp      (hl)
        ret     z
        ld      (hl),a
        push    de                      ; E = the attribute
        ld      a,d                     ; the piece's bitmap, or the empty square
        ELSE
        push    de                      ; E = the attribute
        ld      hl,UBRD                 ; the piece's bitmap, or the empty square
        ld      a,(DSQ)
        add     a,l
        ld      l,a
        jr      nc,.p0
        inc     h
.p0:    ld      a,(hl)
        ENDIF
        or      a
        ld      hl,EMPTY
        jr      z,.p2
        ld      b,a
        and     7
        dec     a                       ; type - 1
        IF STCLK
        cp      4
        jr      c,.p3
        dec     a                       ; (no type 4: no gap)
.p3:    bit     3,b
        jr      z,.p1
        add     a,6                     ; black: the second set
        ELSE
        bit     3,b
        jr      z,.p1
        add     a,7                     ; black: the second set
        ENDIF
.p1:    ld      l,a                     ; x 32
        ld      h,0
        add     hl,hl
        add     hl,hl
        add     hl,hl
        add     hl,hl
        add     hl,hl
        ld      de,PIECES
        add     hl,de
.p2:    ex      de,hl                   ; DE = the 32 bytes
        ld      bc,(DCELL)
        call    .half
        ld      bc,(DCELL)
        inc     b
        call    .half
        pop     de
        ld      bc,(DCELL)
        ld      d,2
        push    de
        call    ATTR
        pop     de
        inc     b
        ld      d,2
        jp      ATTR
.half:  call    SCRAD                   ; 8 pixel lines of the two cells
        ld      b,8
.h1:    ld      a,(de)
        ld      (hl),a
        inc     de
        inc     l
        ld      a,(de)
        ld      (hl),a
        inc     de
        dec     l
        inc     h
        djnz    .h1
        ret

;------------------------------------------------------------------------------
; The panel: clocks (rows 2-3), level (5), who plays (6), the move list (8-17)
;------------------------------------------------------------------------------
DRAWPAN:
        di
        call    DRAWCLKS
        ei
        ld      de,MSGBUF               ; "Level AVG10"
        ld      hl,T_LEVEL
        call    STRCPY
        push    de
        call    LEVNAME                 ; HL = the level's 5 characters
        pop     de
        ld      bc,5
        ldir
        xor     a
        ld      (de),a
        ld      bc,5 * 256 + PANCOL
        ld      hl,MSGBUF
        ld      e,C_TEXT
        call    PRLINE
        ld      hl,T_TWOPL              ; who plays
        ld      a,(TWOPL)
        or      a
        jr      nz,.w1
        ld      hl,T_YOUW
        ld      a,(ENGSIDE)
        or      a
        jr      nz,.w1
        ld      hl,T_YOUB
.w1:    ld      bc,6 * 256 + PANCOL
        ld      e,C_TEXT
        call    PRLINE
        JNEAR   DRAWLIST

; DRAWLIST: the last ten plies (one a line, "12. Nb1-c3", "12...Nb8-c6"). Clobbers all registers.
DRAWLIST:
        ld      hl,(NPL)                ; the first ply shown: NPL - 10, at least 0
        ld      de,LISTN
        or      a
        sbc     hl,de
        jr      nc,.l0
        ld      hl,0
.l0:    ld      b,LISTROW
.l1:    push    bc
        push    hl
        ld      de,(NPL)
        or      a
        sbc     hl,de
        pop     hl
        push    hl
        ld      de,MSGBUF
        jr      nc,.l2                  ; past the last ply: an empty line
        call    PLYLINE
.l2:    xor     a
        ld      (de),a
        pop     hl
        pop     bc
        push    bc
        push    hl
        ld      c,PANCOL
        ld      hl,MSGBUF
        ld      e,C_TEXT
        call    PRLINE
        pop     hl
        pop     bc
        inc     hl
        inc     b
        ld      a,b
        cp      LISTROW + LISTN
        jr      c,.l1
        ret

; PLYLINE: HL = ply -> DE: the move number, "." or "...", the move. Clobbers AF, BC, HL; DE after the text.
PLYLINE:
        push    hl
        ld      a,(STARTST)             ; full move = (ply + (Black began)) / 2 + 1
        or      a
        jr      z,.n1
        inc     hl
.n1:    ld      a,l                     ; A bit 0: 1 = Black's move
        push    af
        srl     h
        rr      l
        inc     hl
        call    NUM3                    ; "  1"
        pop     af
        ld      hl,T_DOTW
        rrca
        jr      nc,.n2
        ld      hl,T_DOTB
.n2:    call    STRCPY
        pop     hl
        JNEAR   MVTXT

; NUM3: HL (0-999) as three characters, right-aligned, at DE. Clobbers AF, BC, HL.
NUM3:   ld      bc,100
        call    .dig
        ld      bc,10
        call    .dig
        ld      a,l
        add     a,'0'
        ld      (de),a
        inc     de
        xor     a                       ; (reset for the next number)
        ld      (NUMLZ),a
        ret
.dig:   xor     a
.d1:    or      a
        sbc     hl,bc
        jr      c,.d2
        inc     a
        jr      .d1
.d2:    add     hl,bc
        ld      c,a
        ld      a,(NUMLZ)
        or      c
        ld      (NUMLZ),a
        ld      a,c
        jr      nz,.d3
        ld      a,' ' - '0'             ; a leading zero is a space
.d3:    add     a,'0'
        ld      (de),a
        inc     de
        ret

; STRCPY: HL -> DE up to the 0 (not copied). Clobbers AF; HL, DE after.
STRCPY: ld      a,(hl)
        or      a
        ret     z
        ld      (de),a
        inc     hl
        inc     de
        jr      STRCPY

;------------------------------------------------------------------------------
; The record. A ply is 3 bytes at MREC + 3 x ply:
;   from | 80h when it captures,  to | 80h check | 08h mate,
;   bits 0-2 the promotion piece (0 none), 3-5 the piece moved, bit 6 castling.
; MVTXT writes it in long algebraic notation: Ng1-f3, e5xd6, e7-e8=Q, O-O-O,
; with + or #.
;------------------------------------------------------------------------------
        IF MODEL128
; RECAD (the 128K): HL = ply -> HL = RECBUF, a copy of its record (REC7 + 3 x ply in bank 7). Every reader reads
; these three bytes and no more; PLAYMV, the one writer, fills RECBUF and hands it to RECPUT. Clobbers AF, DE.
RECAD:  push    bc
        call    REC3                    ; HL = the record's address
        ld      de,RECBUF
        ld      a,RECBANK
        call    BANKA
        ldi
        ldi
        ldi
        ld      a,ZXRAM
        call    BANKA
        ld      hl,RECBUF
        pop     bc
        ret
; RECPUT: HL = ply <- RECBUF. Clobbers AF, BC, DE, HL.
RECPUT: call    REC3
        ex      de,hl
        ld      hl,RECBUF
        ld      a,RECBANK
        call    BANKA
        ldi
        ldi
        ldi
        ld      a,ZXRAM
        jp      BANKA
; REC3: HL = ply -> HL = REC7 + 3 x ply. Clobbers DE.
REC3:   ld      d,h
        ld      e,l
        add     hl,hl
        add     hl,de
        ld      de,REC7
        add     hl,de
        ret
        ELSE
; RECAD: HL = ply -> HL = its record: page 50h + ply / 74, byte 20h + 3 x (ply mod 74) (main.asm: the record
; lives in the hidden screen rows, 224 bytes a pixel line). Clobbers AF, DE.
RECAD:  ld      de,RECPP
        ld      a,HIGH MREC
.r1:    or      a
        sbc     hl,de
        jr      c,.r2
        inc     a
        jr      .r1
.r2:    add     hl,de                   ; L = ply mod 74, A = the page
        ld      d,a
        ld      a,l
        add     a,a
        add     a,l                     ; x 3 (at most 219)
        add     a,LOW MREC
        ld      e,a
        ex      de,hl
        ret
        ENDIF

; MVTXT: HL = ply -> its text at DE. Clobbers AF, BC, HL; DE after the text.
MVTXT:  push    de
        call    RECAD
        pop     de
        ld      a,(hl)                  ; from
        ld      (MVF),a
        inc     hl
        ld      a,(hl)                  ; to
        ld      (MVT),a
        inc     hl
        ld      a,(hl)                  ; info
        ld      (MVI),a
        bit     6,a
        jr      z,.m1
        ld      hl,T_OO                 ; castling: O-O, O-O-O by the king's direction
        ld      a,(MVT)
        and     7
        cp      4
        jr      nc,.c1
        ld      hl,T_OOO
.c1:    call    STRCPY
        jr      .chk
.m1:    rrca                            ; the piece letter (not for a pawn)
        rrca
        rrca
        and     7
        cp      1
        jr      z,.m2
        call    PLETTER
        ld      (de),a
        inc     de
.m2:    ld      a,(MVF)
        and     77h
        call    SQ64
        call    SQTXT
        ld      a,(MVF)
        rlca
        ld      a,'-'
        jr      nc,.m3
        ld      a,'x'
.m3:    ld      (de),a
        inc     de
        ld      a,(MVT)
        and     77h
        call    SQ64
        call    SQTXT
        ld      a,(MVI)
        and     7
        jr      z,.chk
        push    af
        ld      a,'='
        ld      (de),a
        inc     de
        pop     af
        call    PLETTER
        ld      (de),a
        inc     de
.chk:   ld      a,(MVT)
        bit     3,a
        ld      c,'#'
        jr      nz,.k1
        rlca
        ret     nc
        ld      c,'+'
.k1:    ld      a,c
        ld      (de),a
        inc     de
        ret
; PLETTER: A = piece type -> its letter. Clobbers HL.
PLETTER:
        ld      hl,T_PLET
        add     a,l
        ld      l,a
        jr      nc,.p1
        inc     h
.p1:    ld      a,(hl)
        ret

;------------------------------------------------------------------------------
; PLAYMV - play a move: B = from, C = to (0x88), D = the promotion piece or 0
; (queen). Out: CY = illegal (nothing changed). The record, the screen and the
; clocks follow; OVER is set when the game has ended. PLAYMV keeps the moves
; after this ply (R replays them) only when REPLAY = 1.
; Clobbers all registers.
;------------------------------------------------------------------------------
PLAYMV: ld      a,b
        ld      (MVF),a
        ld      a,c
        ld      (MVT),a
        ld      a,d
        ld      (MVP),a
        ld      a,b                     ; the piece and the victim from the program's copy
        call    SQ64
        ld      hl,UBRD
        call    ADDA
        ld      a,(hl)
        and     7
        ld      (MVPC),a                ; the piece's type
        ld      a,(MVT)
        call    SQ64
        ld      hl,UBRD
        call    ADDA
        ld      a,(hl)
        ld      (MVCAP),a               ; the victim (0: none, unless e.p.)
        ld      a,(MVF)
        ld      b,a
        ld      a,(MVT)
        ld      c,a
        ld      a,(MVP)
        ld      d,a
        call    A_PLAY
        ret     c                       ; refused: illegal
        ld      a,0FFh                  ; the hint is spent
        ld      (HINTMV),a
        ld      a,(MVPC)                ; the record: captures (e.p.: a pawn changing file onto an empty
        cp      1                       ; square), castling (a king moving two files), promotions (a
        ld      a,(MVF)                 ; pawn reaching the last rank: the queen when none was asked)
        ld      b,a
        ld      a,(MVT)
        ld      c,a
        ld      e,0                     ; E = the info byte
        jr      nz,.r2
        ld      a,b                     ; pawn
        xor     c
        and     7
        jr      z,.r1
        ld      a,80h                   ; changed file: a capture
        ld      (MVCAP),a
.r1:    ld      a,c
        and     70h
        jr      z,.pr
        cp      70h
        jr      nz,.r3
.pr:    ld      a,(MVP)
        or      a
        jr      nz,.pr1
        ld      a,7
.pr1:   ld      e,a
        jr      .r3
.r2:    ld      a,(MVPC)                ; king: castling
        cp      3
        jr      nz,.r3
        ld      a,b
        sub     c
        jr      nc,.r21
        neg
.r21:   cp      2
        jr      nz,.r3
        set     6,e
.r3:    ld      a,(MVPC)
        add     a,a
        add     a,a
        add     a,a
        or      e
        ld      (MVI),a
        ld      a,(MVCAP)
        or      a
        jr      z,.r4
        set     7,b
.r4:    ld      (MVREC),bc              ; from (| 80h), to
        ld      hl,(NPL)
        call    RECAD
        ld      bc,(MVREC)
        ld      (hl),b
        inc     hl
        ld      (hl),c
        inc     hl
        ld      a,(MVI)
        ld      (hl),a
        push    hl
        ld      hl,(NPL)
        inc     hl
        ld      (NPL),hl
        ld      a,(REPLAY)
        or      a
        jr      nz,.r5
        ld      (NMAX),hl
.r5:    call    SYNC                    ; the position and its state
        ld      (MVSTATE),a
        pop     hl
        dec     hl                      ; the check and mate marks on 'to'
        and     ST_CHECK
        jr      z,.r6
        set     7,(hl)
.r6:    ld      a,(MVSTATE)
        and     ST_MATE
        jr      z,.r7
        set     3,(hl)
.r7:
        IF MODEL128
        ld      hl,(NPL)                ; the ply (NPL is one past it now) into the record in bank 7
        dec     hl
        call    RECPUT
        ENDIF
        ld      a,(MVF)                 ; the last move's squares
        and     77h
        call    SQ64
        ld      (LASTFR),a
        ld      a,(MVT)
        call    SQ64
        ld      (LASTTO),a
        call    TCADD                   ; a tournament control's next period
        call    ENDTEST                 ; OVER from MVSTATE, the record's length
        call    CLKSET
        call    DRAWBRD
        call    DRAWPAN
        or      a
        ret

; ADDA: HL += A. Clobbers AF.
ADDA:   add     a,l
        ld      l,a
        ret     nc
        inc     h
        ret

; ENDTEST: OVER from ENG_STATE's bits (MVSTATE), in python-chess's order (mate, stalemate,
; insufficient material, threefold, fifty moves), then the record's length. Clobbers AF, HL.
ENDTEST:
        ld      a,(MVSTATE)
        ld      l,E_MATE
        bit     1,a
        jr      nz,.e1
        ld      l,E_STALE
        bit     2,a
        jr      nz,.e1
        ld      l,E_INSUF
        bit     5,a
        jr      nz,.e1
        ld      l,E_REP
        bit     4,a
        jr      nz,.e1
        ld      l,E_FIFTY
        bit     3,a
        jr      nz,.e1
        push    de
        ld      hl,(NPL)
        ld      de,MAXPL
        or      a
        sbc     hl,de
        pop     de
        ld      l,E_LIMIT
        jr      nc,.e1
        ld      l,0
.e1:    ld      a,l
        ld      (OVER),a
        ret

; CLKSET: the clock of the side to move runs (none once the game is over). Clobbers AF.
CLKSET: ld      a,(OVER)
        or      a
        ld      a,0FFh
        jr      nz,.c1
        ld      a,(USTM)
.c1:    ld      (RUNSIDE),a
        ret

;------------------------------------------------------------------------------
; The levels: Quirkafleeg ZX's eleven time controls, in its order (T steps
; through them). Xaver has no average-time manager: an "AVG" level is a limit
; of that many seconds a move (its mean is a little below it); INFIN thinks
; until SPACE; 40/2H and 40/1H give each side 2 or 1 hours for every 40 moves;
; G/60, G/10, G/5 a whole game in 60, 10 or 5 minutes. A move's budget under a
; countdown is the time left over the moves to the control plus one (40/x), or
; over 30 (G/x), at least one second.
;------------------------------------------------------------------------------
; CAPK: 0: off; else the ticks a move costs beside its search (AVL)
        IFNDEF CAPK
        DEFINE CAPK 0
        ENDIF
; LEVQ: 0: an AVG level's average is seconds x 51 3/4 ticks; else seconds x (50 + LEVQ / 4), and the account of the cap keeps to the match's seconds (AVL)
        IFNDEF STLO                     ; a decided game: two searched values in a row of -STLO or less, or of STHI or more (centipawns)
        DEFINE STLO 500
        ENDIF
        IFNDEF STHI
        DEFINE STHI 700
        ENDIF
        IFNDEF LEVQ
        DEFINE LEVQ 0
        ENDIF
; LEVP: 0: as above; else 950 to 1030 in steps of 5: an AVG level's average is seconds x LEVP / 20 ticks; the cap's account goes with it (AVL)
        IFNDEF LEVP
        DEFINE LEVP 0
        ENDIF
; SLK0: so many ticks the slack ASLK starts below zero. The first searched move may take ASLK + L - 12 ticks and what passes before the last look at
; the clock is seen; without a start below zero a game of one or two searched moves could stand above the cap. 0: as released.
        IFNDEF SLK0
        DEFINE SLK0 0
        ENDIF
; GCLK 1: the levels by the game keep time for every move the record can still take (GBUDG); 0: as released
        IFNDEF GCLK
        DEFINE GCLK 0
        ENDIF
        IFNDEF GSPARE
        DEFINE GSPARE 40                ; half-moves of 5/16 s
        ENDIF
        IFNDEF GFLOOR
        DEFINE GFLOOR 2                 ; ticks (1/50 s)
        ENDIF
        IFNDEF GSPARE
        DEFINE GSPARE 40                ; half-moves kept back beyond the record's end: 12.5 s
        ENDIF
L_SECS    EQU 0
L_INF     EQU 1
L_TOURN   EQU 2
L_GAME    EQU 3
        IF !NET48                       ; (NET48: textholes.asm)
LEVTAB: DB      "AVG10", L_SECS : DW 10
        DB      "AVG30", L_SECS : DW 30
        DB      "AVG60", L_SECS : DW 60
        DB      "AVG3M", L_SECS : DW 180
        DB      "INFIN", L_INF : DW 0
        DB      "40/2H", L_TOURN : DW 7200
        DB      "40/1H", L_TOURN : DW 3600
        DB      "G/60 ", L_GAME : DW 3600
        DB      "G/10 ", L_GAME : DW 600
        DB      "G/5  ", L_GAME : DW 300
        DB      "AVG5S", L_SECS : DW 5
        ENDIF
NLEV    EQU     11

; LEVREC: HL = the level's record (name 5, type, seconds). Clobbers AF, DE.
        IF NET48
LEVREC: ld      a,(LEVEL)               ; the records lie two to a page of the weights, at 80h and F8h
        srl     a
        ld      e,a
        ld      d,0
        ld      hl,LEVPG
        add     hl,de
        ld      h,(hl)
        ld      a,(LEVEL)               ; (the addition has taken the carry of the shift)
        rra
        ld      l,80h
        ret     nc
        ld      l,0F8h
        ret
LEVPG:  DB      0C9h, 0CCh, 0F2h, 0F5h, 64h, 67h
        ELSE
LEVREC: ld      a,(LEVEL)
        ld      l,a
        ld      h,0
        add     hl,hl
        add     hl,hl
        add     hl,hl
        ld      de,LEVTAB
        add     hl,de
        ret
        ENDIF
LEVNAME EQU     LEVREC
; LEVTYPE: A = the type, HL = the seconds. Clobbers DE.
LEVTYPE:
        call    LEVREC
        ld      de,5
        add     hl,de
        ld      a,(hl)
        inc     hl
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        ex      de,hl
        ret

; RESETCLK: both clocks to 0:00:00, or to a countdown's time; the average manager's accounts emptied.
; Clobbers AF, DE, HL.
RESETCLK:
        ld      hl,0
        ld      (BANK),hl
        IF !SLK0
        ld      (ASLK),hl
        ENDIF
        IF STCLK
        ld      (STATE),hl
        ENDIF
        IF SLK0
        ld      hl,-SLK0
        ld      (ASLK),hl
        ENDIF
        call    LEVTYPE
        cp      L_TOURN
        jr      nc,.r1
        ld      hl,0
        xor     a
        jr      .r2
.r1:    ld      a,1
.r2:    di
        ld      (COUNTD),a
        ld      (CLKW),hl
        ld      (CLKB),hl
        xor     a
        ld      (FRW),a
        ld      (FRB),a
        dec     a
        ld      (FLAGF),a
        ei
        ret

; TCADD: after a move under 40/x, the mover's 40th, 80th ... move adds the period. Clobbers AF, DE, HL.
TCADD:  call    LEVTYPE
        cp      L_TOURN
        ret     nz
        push    hl
        ld      hl,(NPL)                ; the mover's moves: (NPL + 1 - (Black began, mover White ...)) / 2,
        ld      a,(STARTST)             ; i.e. (NPL + (mover is the starter ? 1 : 0)) / 2
        ld      e,a
        ld      a,(USTM)                ; (USTM is the side to move now: the mover is the other)
        xor     8
        cp      e
        jr      nz,.t1
        inc     hl
.t1:    srl     h
        rr      l
        ld      e,40
        call    MOD8                    ; A = HL mod 40
        pop     hl
        or      a
        ret     nz
        ld      a,(USTM)
        xor     8
        ld      de,CLKW
        jr      z,.t2
        ld      de,CLKB
.t2:    di
        ex      de,hl
        ld      a,(hl)
        add     a,e
        ld      (hl),a
        inc     hl
        ld      a,(hl)
        adc     a,d
        ld      (hl),a
        ei
        ret
; MOD8: A = HL mod E (E < 128). Clobbers HL, D.
MOD8:   ld      d,0
.m1:    or      a
        sbc     hl,de
        jr      nc,.m1
        add     hl,de
        ld      a,l
        ret

        IF GCLK
; GBUDG: HL = the seconds left in a level by the game: HL = the engine's ticks, A = 0. A search ends some ticks after its
; limit, and a floor of one second a move ran out of time in long games (calcsim #5487). A move of the least time costs
; .3 s on the clock beside its search, and the search ends its first iteration, so 5/8 s is kept back for every move that the
; record (MAXPL half-moves) can still take, and 12.5 s more (GSPARE half-moves). The first ply is always finished, up to 256
; ticks past the limit: such a move takes 5.6 s, and two of them fit in, beside the 1 to 2 s that short moves lose.
; A move gets GFLOOR ticks and 1/31 of what is free:
; ticks = 13/8 x (left - 5/16 (MAXPL + GSPARE - NPL)) + GFLOOR, at most 5,700. Clobbers BC, DE.
        MACRO   GBUDGB
GBUDG:  ex      de,hl
        ld      hl,MAXPL + GSPARE
        ld      bc,(NPL)
        or      a
        sbc     hl,bc
        ld      b,h
        ld      c,l
        add     hl,hl
        add     hl,hl
        add     hl,bc
        ld      b,4
        call    SRHL                    ; the seconds kept back: 5/16 a half-move
        ex      de,hl
        or      a
        sbc     hl,de
        jr      nc,.g1
        ld      hl,0                    ; nothing free: the floor alone
.g1:    ld      d,h
        ld      e,l
        add     hl,hl
        add     hl,de
        add     hl,hl
        add     hl,hl
        add     hl,de                   ; x 13
        ld      b,3
        call    SRHL
        ld      de,GFLOOR
        add     hl,de
        xor     a
        ret
; SRHL: HL shifted right B times
SRHL:   srl     h
        rr      l
        djnz    SRHL
        ret
        ENDM
        IF !FAST                        ; (FAST: in fast.asm, below the program)
        GBUDGB
        ENDIF
        ENDIF
; BUDGET: HL = the engine's ticks for this move, A = ENG_THINK's flags. Clobbers all registers.
BUDGET: call    LEVTYPE
        cp      L_INF
        jr      nz,.b1
        ld      a,1                     ; infinite: until SPACE
        ret
.b1:    or      a
        jr      nz,.b1t
        call    AVGA                    ; an AVG level: its average in ticks, to the manager
        JNEAR   AVGLIM
.b1t:
        push    af
        ld      a,(ENGSIDE)             ; the time left on the engine's clock
        or      a
        ld      hl,(CLKW)
        jr      z,.b2
        ld      hl,(CLKB)
.b2:    pop     af
        IF GCLK
        cp      L_GAME
        IF FAST
        jp      z,GBUDG
        ELSE
        jr      z,GBUDG
        ENDIF
        ELSE
        ld      e,30                    ; G/x: a thirtieth
        cp      L_GAME
        jr      z,.b4
        ENDIF
        push    hl                      ; 40/x: over the moves to the control + 1
        ld      hl,(NPL)
        srl     h
        rr      l                       ; the engine's moves made (it is to move: NPL / 2 whoever began)
        ld      e,40
        call    MOD8
        ld      e,a
        ld      a,41
        sub     e
        ld      e,a
        pop     hl
.b4:    ld      d,0                     ; HL = HL / E
        ld      bc,0
.b5:    or      a
        sbc     hl,de
        jr      c,.b6
        inc     bc
        jr      .b5
.b6:    ld      h,b
        ld      l,c
        ld      a,h                     ; at least 1 s, at most 1,300 s (ticks fit 16 bits)
        or      l
        jr      nz,.b7
        inc     hl
.b7:    ld      de,1300
        or      a
        sbc     hl,de
        add     hl,de
        jr      c,.secs
        ex      de,hl
.secs:
; SECS50: HL = seconds x 50 (ticks), A = 0. Clobbers BC, DE.
SECS50: add     hl,hl                   ; ticks = seconds x 50 = x 2 + x 16 + x 32
        ld      b,h
        ld      c,l                     ; BC = x 2
        add     hl,hl
        add     hl,hl
        add     hl,hl                   ; x 16
        push    hl
        add     hl,hl                   ; x 32
        pop     de
        add     hl,de                   ; x 48
        add     hl,bc                   ; x 50
        xor     a
        ret

;------------------------------------------------------------------------------
; The average-time manager of the AVG levels (2026.2): the rule of CalcSim Chess C64's average manager (LEO V's
; FAVG, the Xaver harness's "avg" control, X-067), so that an AVG level is an average, as Quirkafleeg's are. A bank
; (BANK) gathers the time the moves save against the average (A ticks, 50 a second) and lends it back an eighth at
; a time: the soft limit S = A + BANK / 8, held to 3/8 A .. 13/8 A, is where the engine stops between iterations
; (half of it when the iteration's move and score are stable: the engine's FSOFT); the hard limit, which aborts an
; iteration, is min(2 A, 9/4 S, ASLK + L - 12) and at least 1, where the slack ASLK + L (L = A + A/16) bounds the
; time a move may take beyond what earlier moves left. The checks: self-play on the 48K model (SPRT zxavg).
; AVGLIM: HL = A (ticks) -> HL = the hard limit, BC = the soft limit, A = ENG_THINK's flags (4: the soft stop).
; Clobbers DE.
        IF STCLK
AVGLIM: ld      (AVT),hl
        ld      de,(BANK)
        ld      b,3
.a0:    sra     d
        rr      e
        djnz    .a0
        add     hl,de                   ; S = A + BANK / 8 (signed)
        push    hl
        call    QUART                   ; 3/8 A = A/4 + A/8
        ld      d,h
        ld      e,l
        srl     h
        rr      l
        add     hl,de
        ex      de,hl                   ; DE = the low bound
        pop     hl
        call    SLT
        jr      nc,.a1
        ex      de,hl                   ; S below it: S = 3/8 A
.a1:    push    hl
        ld      hl,(AVT)                ; 13/8 A = A + A/2 + A/8
        ld      d,h
        ld      e,l
        call    HALF
        add     hl,de
        call    HALF2
        add     hl,de
        ex      de,hl                   ; DE = the high bound
        pop     hl
        call    SLT
        jr      c,.a2
        ex      de,hl                   ; S above it: S = 13/8 A
.a2:    xor     a
        ld      (STATE + 1),a           ; (not 0: this move is shortened, AVGAFT)
        ld      a,(STATE)               ; a decided game, two moves long: S = A/4
        and     0Fh
        cp      5
        jr      z,.a5
        cp      10
        jr      nz,.a6
.a5:    ld      a,(EPCN + 1)            ; and a pawn on the board: without one the lone king is not driven home in a quarter of the time
        ld      d,a
        ld      a,(EPCN + 9)
        or      d
        IF STQ = 100
        jr      z,.a6
        ld      hl,(AVT)                ; (STQ 100: S = A, whatever was saved before)
        ELSE
        jr      z,.a6
        ld      (STATE + 1),a
        call    QUART
        ENDIF
.a6:
        ld      b,h
        ld      c,l                     ; BC = S
        add     hl,hl                   ; 9/4 S = 2 S + S/4
        ld      d,b
        ld      e,c
        call    HALF2
        add     hl,de
        ex      de,hl
        ld      hl,(AVT)                ; min(2 A, 9/4 S)
        ELSE
AVGLIM: ld      (AVT),hl
        ld      de,(BANK)
        sra     d
        rr      e
        sra     d
        rr      e
        sra     d
        rr      e
        add     hl,de                   ; S = A + BANK / 8 (signed)
        push    hl
        ld      hl,(AVT)                ; 3/8 A = A/4 + A/8
        srl     h
        rr      l
        srl     h
        rr      l
        ld      d,h
        ld      e,l
        srl     h
        rr      l
        add     hl,de
        ex      de,hl                   ; DE = the low bound
        pop     hl
        call    SLT
        jr      nc,.a1
        ld      h,d                     ; S below it: S = 3/8 A
        ld      l,e
.a1:    push    hl
        ld      hl,(AVT)                ; 13/8 A = A + A/2 + A/8
        ld      d,h
        ld      e,l
        srl     d
        rr      e
        add     hl,de
        srl     d
        rr      e
        srl     d
        rr      e
        add     hl,de
        ex      de,hl                   ; DE = the high bound
        pop     hl
        call    SLT
        jr      c,.a2
        ld      h,d                     ; S above it: S = 13/8 A
        ld      l,e
.a2:    ld      b,h
        ld      c,l                     ; BC = S
        add     hl,hl                   ; 9/4 S = 2 S + S/4
        ld      d,b
        ld      e,c
        srl     d
        rr      e
        srl     d
        rr      e
        add     hl,de
        ex      de,hl
        ld      hl,(AVT)                ; min(2 A, 9/4 S)
        ENDIF
        add     hl,hl
        call    UMIN
        push    hl
        call    AVL                     ; DE = L
        ld      hl,(ASLK)
        add     hl,de
        ld      de,12
        or      a
        sbc     hl,de                   ; ASLK + L - 12
        jp      p,.a3
        ld      hl,36                   ; (as the rule: below zero, 36 ticks)
.a3:    ex      de,hl
        pop     hl
        call    UMIN
        ld      a,h
        or      l
        jr      nz,.a4
        inc     hl
.a4:    ld      a,4
        ret
        IF STCLK
; ACCADD: HL = min(HL + DE - the move's ticks, 16383), signed (the low bound cannot be crossed: a hard limit is below A there). Clobbers AF, DE.
ACCADD: add     hl,de
        ld      de,(RESB + R_TICKS)
        or      a
        sbc     hl,de
        ld      de,16383
        call    SLT
        ret     c
        ex      de,hl
        ret
        ENDIF
; AVGAFT: after a searched move (RESB's kind 0) of an AVG level: BANK += A - used (held to -16384 .. 16383),
; ASLK = min(ASLK + L - used, 16383). Clobbers AF, DE, HL.
AVGAFT: call    LEVTYPE
        or      a
        ret     nz                      ; not an AVG level
        ld      a,(RESB + R_KIND)
        or      a
        ret     nz                      ; a book or only move: no accounts
        IF STCLK && STQ != 100
        ld      a,(STATE + 1)           ; a shortened move gives nothing to the accounts: its time came back as moves of twice the average
        or      a
        jr      nz,JUDGE
        ENDIF
        IF !STCLK                       ; 2026.5 (48K) and 2026.6 (128K): the released bytes
        call    AVGA
        ld      (AVT),hl
        ld      de,(RESB + R_TICKS)
        ld      hl,(BANK)
        ld      bc,(AVT)
        add     hl,bc
        or      a
        sbc     hl,de
        ld      de,16383                ; (the low bound cannot be crossed: a hard limit is below A there)
        call    SLT
        jr      c,.f1
        ex      de,hl
.f1:    ld      (BANK),hl
        call    AVL
        ld      hl,(ASLK)
        add     hl,de
        ld      de,(RESB + R_TICKS)
        or      a
        sbc     hl,de
        ld      de,16383
        call    SLT
        jr      c,.f2
        ex      de,hl
.f2:    ld      (ASLK),hl
        ret
        ENDIF
        IF STCLK
        call    AVGA
        ld      (AVT),hl
        ex      de,hl
        ld      hl,(BANK)
        call    ACCADD
        ld      (BANK),hl
        call    AVL
        ld      hl,(ASLK)
        call    ACCADD
        ld      (ASLK),hl
; The state of the game. After two searched moves in a row whose own value is -500 centipawns or less, or 700 or more, the
; soft limit is a quarter of the average (AVGLIM) while a pawn is on the board, until a value lies between; the average is 3.5 % larger for it (AVGA).
; The rule is that of CalcSim Chess C64; the two numbers come from games of the engine's C model.
; JUDGE (AVGAFT runs into it): STATE's low bits = the last two values, two bits each: 1 won, 2 lost, 0 between. Clobbers AF, DE, HL.
JUDGE:  ld      hl,(RESB + R_SCORE)     ; the engine's view, biased by 8000h
        ld      de,8000h + STHI
        xor     a
        sbc     hl,de
        jr      nc,.won
        ld      de,STHI + STLO - 1
        add     hl,de                   ; CY: above -STLO
        jr      c,.set
        inc     a
.won:   inc     a
.set:   ld      hl,STATE
        sla     (hl)
        sla     (hl)
        or      (hl)
        ld      (hl),a
        ret
; QUART: HL = A/4 (A in AVT). Clobbers F.
QUART:  ld      hl,(AVT)
        srl     h
        rr      l
        srl     h
        rr      l
        ret
; HALF2: DE = DE / 4; HALF: DE = DE / 2. Clobber F.
HALF2:  call    HALF
HALF:   srl     d
        rr      e
        ret
; AVGA: HL = seconds -> HL = the average in ticks, seconds x 51 3/4; A = 0. Clobbers BC, DE.
        IF LEVP
        ASSERT  !LEVQ && LEVP >= 950 && LEVP <= 1030 && LEVP % 5 = 0
LEVU    EQU     LEVP > 1000             ; more than 50 ticks a second
        IF LEVU
LEVN    EQU     LEVP / 5 - 200          ; quarters of a tick a second beside the 50
        ELSE
LEVN    EQU     200 - LEVP / 5
        ENDIF
        MACRO   LEVADD                  ; HL more or less DE
        IF LEVU
        add     hl,de
        ELSE
        or      a
        sbc     hl,de
        ENDIF
        ENDM
        IF LEVN = 0
AVGA    EQU     SECS50
        ELSE
AVGA:   push    hl
        call    SECS50
        pop     de                      ; (no AVG level is above 255 seconds)
        REPT    LEVN / 4
        LEVADD
        ENDR
        IF LEVN & 3
        srl     e
        IF LEVN & 2
        LEVADD
        ENDIF
        IF LEVN & 1
        srl     e
        LEVADD
        ENDIF
        ENDIF
        ret
        ENDIF
        ELSEIF LEVQ
AVGA:   push    hl                      ; (LEVQ: seconds x (50 + LEVQ / 4))
        call    SECS50
        pop     de
        REPT    LEVQ / 4
        add     hl,de
        ENDR
        IF LEVQ & 3
        srl     e                       ; (no AVG level is above 255 seconds)
        IF LEVQ & 2
        add     hl,de
        ENDIF
        IF LEVQ & 1
        srl     e
        add     hl,de
        ENDIF
        ENDIF
        ret
        ELSE
AVGA:   push    hl
        call    SECS50
        pop     de
        add     hl,de
        add     hl,de
        srl     e                       ; (no AVG level is above 255 seconds)
        srl     e
        sbc     hl,de
        ret
        ENDIF
        ELSE
AVGA    EQU     SECS50
        ENDIF
; AVL: DE = L (A in AVT), the time a move adds to what the later ones may take: A + A/16; with CAPK, 35/32 A - CAPK. No game's mean may pass 17/15 of
; the level on the match clock, and that clock also counts what lies outside the search, CAPK ticks a move as measured. Clobbers AF.
AVL:    push    hl
        ld      hl,(AVT)
        ld      d,h
        ld      e,l
        IF LEVQ                         ; A + LEVC / 128 A, the largest such share that stays within 17/15 of the level's seconds
LEVC      EQU     (56600 * 128) / (50000 + 250 * LEVQ) - 128
        ASSERT  STCLK && CAPK && LEVC > 0 && LEVC < 8
        call    HALF2
        call    HALF2
        call    HALF
        IF LEVC & 4
        add     hl,de
        ENDIF
        IF LEVC & 3
        call    HALF
        IF LEVC & 2
        add     hl,de
        ENDIF
        IF LEVC & 1
        call    HALF
        add     hl,de
        ENDIF
        ENDIF
        ELSE
        IF STCLK
        call    HALF2
        call    HALF2
        ELSE
        srl     d
        rr      e
        srl     d
        rr      e
        srl     d
        rr      e
        srl     d
        rr      e
        ENDIF
        add     hl,de
        IF CAPK
        srl     d
        rr      e
        add     hl,de                   ; A + A/16 + A/32: the cap, 17/15 of the level's seconds
        ENDIF
        ENDIF
        IF CAPK
        ld      de,-CAPK
        add     hl,de                   ; less what a move costs beside its search
        ENDIF
        ex      de,hl
        pop     hl
        ret
; SLT: CY = HL < DE, signed. Clobbers AF.
SLT:    ld      a,h
        xor     d
        jp      m,.s1                   ; signs differ: HL is the smaller when it is negative
        push    hl
        or      a
        sbc     hl,de
        pop     hl
        ret
.s1:    ld      a,h
        rla
        ret
; UMIN: HL = min(HL, DE), unsigned. Clobbers AF.
UMIN:   push    hl
        or      a
        sbc     hl,de
        pop     hl
        ret     c
        ex      de,hl
        ret

;------------------------------------------------------------------------------
; COMPMV - the engine's move
;------------------------------------------------------------------------------
COMPMV: call    KFLUSH
        ld      hl,T_THINK
        call    SETSTAT
        call    BUDGET
        ld      de,0                    ; no node budget
        push    af
        ld      a,1
        ld      (THINKF),a
        pop     af
        call    A_THINK                 ; HL = the result block
        xor     a
        ld      (THINKF),a
        IF MODEL128
        call    STRIPHL                 ; the strip from the final result: its PV starts with the move played
        ENDIF
        ld      de,RESB
        ld      bc,R_PV + 6
        ldir
        call    AVGAFT                  ; the average manager's accounts
        ld      bc,STATROW * 256 + 31
        ld      a,' '
        call    PRCHAT                  ; the spinner off
        ld      a,(FLAGF)               ; its flag fell during the search: lost on time
        ld      hl,ENGSIDE
        cp      (hl)
        jr      nz,.c1
        ld      a,E_TIME
        ld      (OVER),a
        call    CLKSET
        jp      SHOWSTAT
.c1:    ld      a,(RESB + R_BEST)
        ld      b,a
        ld      a,(RESB + R_BEST + 1)
        ld      c,a
        ld      a,(RESB + R_BEST + 2)
        and     7
        ld      d,a
        xor     a
        ld      (REPLAY),a
        call    PLAYMV
        IF MODEL128
        call    BEEP                    ; the engine has moved: a short tone
        ENDIF
        JNEAR   SHOWSTAT

; CBTHINK - the engine's iteration callback (IX = the result block; interrupts on, the engine's
; stack): "Thinking  depth 5  e2e4". Keeps nothing it need not: APIIT saves the main registers
; and IX, IY; no alternate register is touched here.
CBTHINK:
        IF MODEL128
        call    STRIPCB                 ; the analysis strip (rows 17-23) from the result block
        ENDIF
        ld      de,MSGBUF
        ld      hl,T_THINK
        call    STRCPY
        ld      hl,T_DEPTH              ; "Thinking d  5|best e2e4"
        call    STRCPY
        ld      l,(ix + R_DEPTH)
        ld      h,0
        call    NUM3
        ld      hl,T_BEST
        call    STRCPY
        ld      a,(ix + R_BEST)
        call    SQ64
        call    SQTXT
        ld      a,(ix + R_BEST + 1)
        call    SQ64
        call    SQTXT
        xor     a
        ld      (de),a
        ld      hl,MSGBUF
        JNEAR   SETSTAT

;------------------------------------------------------------------------------
; The status line (row 19, to column 30; 31 is the spinner's) and the input line (row 20)
;------------------------------------------------------------------------------
SETSTAT:
        push    hl
        ld      b,STATROW
        call    CLRPAN
        ld      b,STATROW + 1
        call    CLRPAN
        pop     de                      ; DE = the text: line 1, then after "|" line 2
        ld      bc,STATROW * 256 + PANCOL
.s1:    push    bc
        call    SCRAD
        pop     bc
.s2:    ld      a,(de)
        or      a
        jr      z,.s4
        inc     de
        cp      "|"
        jr      z,.s3
        push    de
        push    bc
        call    PRCH
        pop     bc
        pop     de
        jr      .s2
.s3:    inc     b
        jr      .s1
.s4:    ld      bc,STATROW * 256 + PANCOL
        ld      d,32 - PANCOL - 1       ; (column 31 is the thinking bar's)
        ld      e,C_STAT
        call    ATTR
        ld      bc,(STATROW + 1) * 256 + PANCOL
        ld      d,32 - PANCOL
        ld      e,C_STAT
        jp      ATTR

; SHOWSTAT: the state of the game in words. Clobbers all registers.
SHOWSTAT:
        ld      a,(OVER)
        or      a
        jr      z,.s1
        ld      hl,ENDTXT - 2           ; "Checkmate 1-0" etc.
        add     a,a
        call    ADDA
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        ex      de,hl
        ld      de,MSGBUF
        call    STRCPY
        ld      a,"|"                   ; the score on line 2: mate and time decide, the rest draw
        ld      (de),a
        inc     de
        ld      a,(OVER)
        ld      hl,T_DRAW
        cp      E_MATE
        jr      z,.win
        cp      E_TIME
        jr      nz,.s0
        ld      a,(FLAGF)               ; the flag's side lost
        xor     8
        jr      .w0
.win:   ld      a,(USTM)                ; the side to move is mated
        xor     8
.w0:    ld      hl,T_10
        or      a
        jr      z,.s0
        ld      hl,T_01
.s0:    call    STRCPY
        xor     a
        ld      (de),a
        ld      hl,MSGBUF
        jp      SETSTAT
.s1:    ld      a,(EDITF)
        or      a
        ld      hl,T_EDITST
        jp      nz,SETSTAT
        ld      a,(TWOPL)
        or      a
        jr      z,.s2
        ld      hl,T_WMOVE
        ld      a,(USTM)
        or      a
        jr      z,.s3
        ld      hl,T_BMOVE
        jr      .s3
.s2:    ld      hl,T_YOURMV
.s3:    ld      de,MSGBUF
        call    STRCPY
        ld      a,(CHKSQ)
        cp      64
        jr      nc,.s4
        ld      hl,T_CHECK              ; "|Check!"
        call    STRCPY
.s4:    xor     a
        ld      (de),a
        ld      hl,MSGBUF
        jp      SETSTAT

; DRAWIN: the input line "> e2e4_"
DRAWIN: ld      b,INROW
        call    CLRPAN
        ld      de,MSGBUF
        ld      a,'>'
        ld      (de),a
        inc     de
        ld      a,' '
        ld      (de),a
        inc     de
        ld      hl,INBUF
        ld      a,(INLEN)
        or      a
        jr      z,.d1
        ld      c,a
        ld      b,0
        ldir
.d1:    ld      a,'_'
        ld      (de),a
        inc     de
        xor     a
        ld      (de),a
        ld      bc,INROW * 256 + PANCOL
        ld      hl,MSGBUF
        ld      e,C_INPUT
        jp      PRATA

;------------------------------------------------------------------------------
; The whole screen
;------------------------------------------------------------------------------
REDRAW: ld      a,1
        ld      (CLKVIS),a
        call    CLS
        ld      bc,0 * 256 + PANCOL
        ld      hl,T_NAME1
        ld      e,C_TITLE
        call    PRATA
        ld      bc,1 * 256 + PANCOL
        ld      hl,T_NAME2
        ld      e,C_TITLE
        call    PRATA
        call    DRAWBRD
        call    DRAWPAN
        call    SHOWSTAT
        call    DRAWIN
        ld      bc,KEYROW * 256 + PANCOL
        ld      hl,T_KEYS1
        ld      e,C_LABEL
        jp      PRATA

;------------------------------------------------------------------------------
; NEWGAME - the start position; you play White (S: the engine takes the side to
; move); the level stays; the clocks restart and White's runs.
;------------------------------------------------------------------------------
NEWGAME:
        call    A_NEW
        xor     a
        ld      (STARTST),a
        ld      (TWOPL),a
        IF FAST48
        call    TURN                    ; (keeps A)
        ELSE
        ld      (FLIP),a
        IF FAST
        call    UNSHOW                  ; (keeps A)
        ENDIF
        ENDIF
        ld      (OVER),a
        ld      (EDITF),a
        ld      (INLEN),a
        ld      h,a
        ld      l,a
        ld      (NPL),hl
        ld      (NMAX),hl
        ld      a,8
        ld      (ENGSIDE),a
        call    MARKSOFF
        call    RESETCLK
        call    SYNC
        call    CLKSET
        IF MODEL128
        call    STRIPCLR
        ENDIF
        JNEAR   REDRAW

; MARKSOFF: no last move, cursor, taken square or hint. Clobbers AF.
MARKSOFF:
        ld      a,0FFh
        ld      (LASTFR),a
        ld      (LASTTO),a
        ld      (CURSQ),a
        ld      (SELSQ),a
        ld      (HINTMV),a
        ret

;------------------------------------------------------------------------------
; MAINLP - the engine moves when it is its turn; otherwise a key is handled
;------------------------------------------------------------------------------
MAINLP: ld      a,(OVER)
        ld      hl,EDITF
        or      (hl)
        ld      hl,TWOPL
        or      (hl)
        jr      nz,.h
        ld      a,(USTM)
        ld      hl,ENGSIDE
        cp      (hl)
        jr      nz,.h
        call    COMPMV
        jr      MAINLP
.h:     call    WAITKEY
        call    HANDLE
        jr      MAINLP

; WAITKEY: A = a key, or 0 when a clock's flag has fallen in the game (handled once)
WAITKEY:
        ld      a,(OVER)
        or      a
        jr      nz,.w1
        ld      a,(FLAGF)
        cp      0FFh
        ld      a,0
        ret     nz
.w1:    call    KEYQ
        ret     nz
        halt
        jr      WAITKEY

;------------------------------------------------------------------------------
; HANDLE - A = a key (0: a flag fell)
;------------------------------------------------------------------------------
HANDLE: or      a
        jr      nz,.k0
        ld      a,E_TIME                ; the flag: the game is lost on time
        ld      (OVER),a
        call    CLKSET
        jp      SHOWSTAT
.k0:    cp      K_ENTER
        JNEAR   z,ONENTER
        cp      K_DEL
        jr      z,.del
        cp      '0'                     ; 0 deletes too (Quirkafleeg's key)
        jr      z,.del
        cp      K_LEFT
        jr      c,.k1
        cp      K_UP + 1
        jp      c,CURSOR
.k1:    cp      'A'
        jr      c,.k2
        cp      'Z' + 1
        jr      nc,.k2
        add     a,20h                   ; upper case read as lower case
.k2:    cp      ' '
        ret     z                       ; SPACE: only the search listens
        ld      b,a
        ld      a,(INLEN)
        cp      6
        ret     nc
        ld      e,a
        ld      d,0
        ld      hl,INBUF
        add     hl,de
        ld      (hl),b
        inc     a
        ld      (INLEN),a
        jp      DRAWIN
.del:   ld      a,(INLEN)
        or      a
        ret     z
        dec     a
        ld      (INLEN),a
        jp      DRAWIN

; ENTER: the typed line, or the cursor's square
ONENTER:
        ld      a,(INLEN)
        or      a
        jp      z,CURENTER
        ld      (LINELEN),a
        ld      hl,INBUF                ; the line, 0-terminated
        ld      e,a
        ld      d,0
        add     hl,de
        ld      (hl),0
        xor     a
        ld      (INLEN),a
        call    DRAWIN
        ld      a,(LINELEN)
        ld      e,a
        ld      a,(EDITF)
        or      a
        jp      nz,EDITLINE
        ld      a,e
        cp      1
        JNEAR   z,COMMAND
        cp      4
        jr      c,.bad
        cp      6
        jr      nc,.bad
        call    PARSEMV                 ; B, C, D or CY
        jr      c,.bad
        ld      a,(OVER)
        or      a
        ld      hl,T_OVERNO
        jp      nz,SETSTAT
        xor     a
        ld      (REPLAY),a
        call    PLAYMV
        jr      c,.ill
        call    SELOFF
        jp      SHOWSTAT
.ill:   ld      hl,T_ILLEG
        jp      SETSTAT
.bad:   ld      hl,T_WHAT
        jp      SETSTAT

; PARSEMV: INBUF = "e2e4" or "e7e8n" -> B, C (0x88), D (2 N, 5 B, 6 R, 7 Q; 0 none); CY = not a move.
PARSEMV:
        ld      hl,INBUF
        call    PSQ
        ret     c
        ld      b,a
        call    PSQ
        ret     c
        ld      c,a
        ld      d,0
        ld      a,(hl)
        or      a
        ret     z                       ; four characters: no promotion piece
        inc     hl
        ld      e,a
        ld      a,(hl)                  ; nothing may follow the piece
        or      a
        scf
        ret     nz
        ld      a,e
        ld      hl,T_PROMO              ; "nbrq" -> 2, 5, 6, 7
        ld      e,0
.p1:    cp      (hl)
        jr      z,.p2
        inc     hl
        inc     e
        bit     2,e
        jr      z,.p1
        scf
        ret
.p2:    ld      a,e
        ld      hl,T_PTYPE
        call    ADDA
        ld      d,(hl)
        or      a
        ret
; PSQ: (HL) = "e4" -> A = the 0x88 square, HL + 2; CY = not a square.
PSQ:    ld      a,(hl)
        sub     'a'
        cp      8
        ccf
        ret     c
        ld      e,a
        inc     hl
        ld      a,(hl)
        sub     '1'
        cp      8
        ccf
        ret     c
        inc     hl
        rlca
        rlca
        rlca
        rlca
        or      e
        ret

; COMMAND: one letter (Quirkafleeg ZX's commands; I is this program's key list)
COMMAND:
        ld      a,(INBUF)
        ld      hl,CMDTAB
.c1:    ld      b,a
        ld      a,(hl)
        or      a
        jr      z,.c3
        cp      b
        jr      z,.c2
        ld      a,b
        inc     hl
        inc     hl
        inc     hl
        jr      .c1
.c2:    inc     hl
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        ex      de,hl
        jp      (hl)
.c3:    ld      hl,T_WHAT
        jp      SETSTAT
CMDTAB: DB      'n' : DW CMD_N
        DB      'b' : DW CMD_B
        DB      'r' : DW CMD_R
        DB      's' : DW CMD_S
        DB      't' : DW CMD_T
        DB      'e' : DW CMD_E
        DB      'h' : DW CMD_H
        DB      'm' : DW CMD_M
        DB      'c' : DW CMD_C
        DB      'f' : DW CMD_F
        DB      'p' : DW CMD_P
        DB      'i' : DW CMD_I
        DB      '?' : DW CMD_I
        DB      0

CMD_N:  jp      NEWGAME

; B: one move back, to your turn (two plies when the engine played the last one)
CMD_B:  ld      hl,(NPL)
        ld      a,h
        or      l
        ld      hl,T_NOBACK
        jp      z,SETSTAT
        call    BACK1
        ld      a,(TWOPL)
        or      a
        jr      nz,.b1
        ld      a,(USTM)
        ld      hl,ENGSIDE
        cp      (hl)
        jr      nz,.b1
        ld      hl,(NPL)
        ld      a,h
        or      l
        call    nz,BACK1
.b1:    jr      AFTERNAV
BACK1:  call    A_TAKEBK
        ld      hl,(NPL)
        dec     hl
        ld      (NPL),hl
        jp      SYNC

; AFTERNAV: after B or R: the marks from the record, the game running again, the screen
AFTERNAV:
        IF MODEL128
        call    STRIPCLR                ; the last analysis belongs to another position now
        ENDIF
        call    MARKSOFF
        ld      hl,(NPL)
        ld      a,h
        or      l
        jr      z,.a1
        dec     hl
        call    RECAD
        ld      a,(hl)
        and     77h
        call    SQ64
        ld      (LASTFR),a
        inc     hl
        ld      a,(hl)
        and     77h
        call    SQ64
        ld      (LASTTO),a
.a1:    call    SYNC
        ld      (MVSTATE),a
        call    ENDTEST
        call    CLKSET
        call    DRAWBRD
        call    DRAWPAN
        jp      SHOWSTAT

; R: one move forward (to your turn), from the record
CMD_R:  ld      hl,(NPL)
        ld      de,(NMAX)
        or      a
        sbc     hl,de
        ld      hl,T_NOFWD
        jp      nc,SETSTAT
        call    FWD1
        ld      a,(TWOPL)
        or      a
        jr      nz,AFTERNAV
        ld      a,(USTM)
        ld      hl,ENGSIDE
        cp      (hl)
        jr      nz,AFTERNAV
        ld      hl,(NPL)
        ld      de,(NMAX)
        or      a
        sbc     hl,de
        call    c,FWD1
        jr      AFTERNAV
FWD1:   ld      hl,(NPL)
        call    RECAD
        ld      a,(hl)
        and     77h
        ld      b,a
        inc     hl
        ld      a,(hl)
        and     77h
        ld      c,a
        inc     hl
        ld      a,(hl)
        and     7
        ld      d,a
        ld      a,1
        ld      (REPLAY),a
        call    PLAYMV
        xor     a
        ld      (REPLAY),a
        ret

; S: the engine takes the side to move; you play the other, at the bottom
CMD_S:  ld      a,(USTM)
        ld      (ENGSIDE),a
        xor     a
        ld      (TWOPL),a
        ld      a,(ENGSIDE)
        or      a
        ld      a,0
        jr      nz,.s1
        inc     a
.s1:
        IF FAST48
        call    TURN                    ; (keeps A)
        ELSE
        ld      (FLIP),a
        IF FAST
        call    UNSHOW                  ; (keeps A)
        ENDIF
        ENDIF
        call    SELOFF
        call    DRAWBRD
        call    DRAWPAN
        jp      SHOWSTAT

; T: the next time control; the clocks restart
CMD_T:  ld      a,(LEVEL)
        inc     a
        cp      NLEV
        jr      c,.t1
        xor     a
.t1:    ld      (LEVEL),a
        call    RESETCLK
        call    DRAWPAN
        jp      SHOWSTAT

; H: the hint, the move the engine would play for you: a search of 1,024 nodes (about 4 s on the 48K)
; on the position as it stands; the board and the record are not changed
CMD_H:  ld      a,(OVER)
        or      a
        ld      hl,T_NOHINT
        jp      nz,SETSTAT
        ld      hl,T_HINTING
        call    SETSTAT
        ld      a,1
        ld      (THINKF),a
        ld      hl,7FFFh
        ld      de,1024                 ; the node budget, no time limit (flag bit 0)
        ld      a,1
        call    A_THINK
        xor     a
        ld      (THINKF),a
        IF MODEL128
        call    STRIPHL
        ENDIF
        push    hl
        ld      bc,STATROW * 256 + 31
        ld      a,' '
        call    PRCHAT
        pop     hl
        ld      a,(hl)                  ; R_BEST: from, to
        ld      (HINTMV),a
        inc     hl
        ld      a,(hl)
        ld      (HINTMV + 1),a
        ld      de,MSGBUF
        ld      hl,T_HINT
        call    STRCPY
        ld      a,(HINTMV)
        call    SQ64
        call    SQTXT
        ld      a,(HINTMV + 1)
        call    SQ64
        call    SQTXT
        xor     a
        ld      (de),a
        ld      hl,MSGBUF
        jp      SETSTAT

; M: two players (the engine off), and back
CMD_M:  ld      a,(TWOPL)
        xor     1
        ld      (TWOPL),a
        jr      nz,.m1
        ld      a,(USTM)                ; the engine back on: it plays the side not to move
        xor     8
        ld      (ENGSIDE),a
.m1:    call    DRAWPAN
        jp      SHOWSTAT

; C: the clocks stop, or run again
CMD_C:  ld      a,(CLKON)
        xor     1
        ld      (CLKON),a
        ld      hl,T_CLKOFF
        jp      z,SETSTAT
        ld      hl,T_CLKON
        jp      SETSTAT

; F: the board turned round
CMD_F:  ld      a,(FLIP)
        xor     1
        IF FAST48
        call    TURN                    ; (keeps A)
        ELSE
        ld      (FLIP),a
        IF FAST
        call    UNSHOW                  ; (keeps A)
        ENDIF
        ENDIF
        jp      DRAWBRD

; P: Quirkafleeg's pondering switch; Xaver does not ponder
CMD_P:  ld      hl,T_NOPOND
        jp      SETSTAT

; I (or ?): the keys, on a page of their own
CMD_I:  xor     a
        ld      (CLKVIS),a
        call    CLS
        ld      hl,HELPT
        ld      b,0
        IF NET48
; The key page lies in places of the weights nobody reads: the own king's on the files e to h (the views are mirrored), bytes C4h-C7h, CCh-CFh .. FCh-FEh
; of a page; byte FFh is the next page (build.sh). FENBUF takes a line.
.i1:    ld      de,FENBUF
.k1:    ld      a,(hl)
        cp      0FFh
        jr      z,.i2
        ld      (de),a
        inc     de
        ld      c,a
        inc     l
        set     2,l
        ld      a,l
        inc     a
        jr      nz,.k2
        ld      h,(hl)
        ld      l,LOW HELPT
.k2:    ld      a,c
        or      a
        jr      nz,.k1
        push    hl
        ld      hl,FENBUF
        ld      c,a
        ld      e,C_TITLE
        cp      b
        jr      z,.k3
        ld      e,C_TEXT
.k3:    call    PRATA
        pop     hl
        inc     b
        jr      .i1
        ELSE
.i1:    ld      a,(hl)
        cp      0FFh
        jr      z,.i2
        IF !MODEL128
        cp      0FEh                    ; the page's second piece (textkeys.asm)
        jr      nz,.i3
        ld      hl,HELPT2
        ENDIF
.i3:    push    hl
        ld      c,0
        ld      e,C_TEXT
        ld      a,b
        or      a
        jr      nz,.i0
        ld      e,C_TITLE
.i0:    call    PRATA
        pop     hl
        call    STRLEN
        inc     a
        call    ADDA
        inc     b
        jr      .i1
        ENDIF
.i2:    call    KFLUSH
        call    GETKEY
        jp      REDRAW

;------------------------------------------------------------------------------
; The cursor: CAPS SHIFT 5-8 move it over the board (as seen: flipped, the
; directions follow the picture); ENTER takes the piece under it, ENTER again
; puts it on the square under it (a pawn reaching the last rank becomes a queen;
; type e7e8n for another piece).
;------------------------------------------------------------------------------
CURSOR: ld      b,a
        ld      a,(CURSQ)
        cp      0FFh
        jr      nz,.c1
        ld      a,12                    ; first shown on e2, or e7 with Black at the bottom
        ld      hl,FLIP
        bit     0,(hl)
        jr      z,.c0
        ld      a,52
.c0:    ld      (CURSQ),a
        jp      DRAWSQ
.c1:    ld      c,a                     ; C = the old square
        ld      a,(FLIP)                ; flipped: left/right and up/down swap
        or      a
        ld      a,b
        jr      z,.c2
        xor     1                       ; 08h <-> 09h, 0Ah <-> 0Bh
.c2:    ld      b,c
        cp      K_LEFT
        jr      nz,.c3
        ld      a,c
        and     7
        ret     z
        dec     c
        jr      .c7
.c3:    cp      K_RIGHT
        jr      nz,.c4
        ld      a,c
        and     7
        cp      7
        ret     z
        inc     c
        jr      .c7
.c4:    cp      K_DOWN
        jr      nz,.c5
        ld      a,c
        sub     8
        ret     c
        ld      c,a
        jr      .c7
.c5:    ld      a,c                     ; up
        add     a,8
        cp      64
        ret     nc
        ld      c,a
.c7:    ld      a,c
        ld      (CURSQ),a
        push    bc
        call    DRAWSQ
        pop     bc
        ld      a,b
        jp      DRAWSQ

CURENTER:
        ld      a,(CURSQ)
        cp      0FFh
        ret     z
        ld      a,(EDITF)
        or      a
        ret     nz
        ld      a,(SELSQ)
        cp      0FFh
        jr      nz,.e2
        ld      a,(CURSQ)               ; take: a piece of the side to move
        ld      hl,UBRD
        call    ADDA
        ld      a,(hl)
        or      a
        jr      z,.e1
        and     8
        ld      hl,USTM
        cp      (hl)
        jr      nz,.e1
        ld      a,(CURSQ)
        ld      (SELSQ),a
        jp      DRAWSQ
.e1:    ld      hl,T_TAKE
        jp      SETSTAT
.e2:    ld      hl,CURSQ                ; the same square again: put it back
        cp      (hl)
        jr      z,SELOFF
        ld      a,(OVER)
        or      a
        ld      hl,T_OVERNO
        jp      nz,SETSTAT
        ld      a,(SELSQ)
        call    SQ88
        ld      d,a
        ld      a,(CURSQ)
        call    SQ88
        ld      c,a
        ld      b,d
        ld      d,0
        xor     a
        ld      (REPLAY),a
        call    PLAYMV
        jr      c,.e3
        call    SELOFF
        jp      SHOWSTAT
.e3:    call    SELOFF
        ld      hl,T_ILLEG
        jp      SETSTAT
; SELOFF: no square taken
SELOFF: ld      a,(SELSQ)
        cp      0FFh
        ret     z
        ld      b,a
        ld      a,0FFh
        ld      (SELSQ),a
        ld      a,b
        jp      DRAWSQ

;------------------------------------------------------------------------------
; E: setting up a position, in Quirkafleeg ZX's words: "e4wn" puts a white
; knight on e4 (pieces p n b r q k, colours w b), "e4" empties e4, "c" clears
; the board, "i" sets the initial position; "w" or "b" ends with that side to
; move. The position is checked: one king each, no pawn on the first or last
; rank, the side not to move not in check. Castling rights follow from kings
; and rooks on their home squares; no e.p. square; the record starts here.
;------------------------------------------------------------------------------
CMD_E:  ld      a,1
        ld      (EDITF),a
        call    MARKSOFF
        ld      a,0FFh
        ld      (CHKSQ),a
        call    DRAWBRD
        jp      SHOWSTAT

EDITLINE:
        ld      a,e                     ; E = the length
        cp      1
        jr      z,.one
        cp      2
        jr      z,.two
        cp      4
        jr      nz,.bad
        ld      hl,INBUF                ; "e4wn"
        call    PSQ
        jr      c,.bad
        call    SQ64
        push    af
        ld      a,(hl)
        ld      c,0
        cp      'w'
        jr      z,.c1
        ld      c,8
        cp      'b'
        jr      nz,.bad1
.c1:    inc     hl
        ld      a,(hl)                  ; the piece: "pnk-brq", type = index + 1
        ld      hl,T_PCHARS
        ld      b,1
.c2:    cp      (hl)
        jr      z,.c3
        inc     hl
        inc     b
        bit     3,b
        jr      z,.c2
        jr      .bad1
.c3:    cp      '-'
        jr      z,.bad1
        ld      a,b
        or      c
        ld      c,a
        pop     af
        jr      .put
.two:   ld      hl,INBUF                ; "e4": empty
        call    PSQ
        jr      c,.bad
        call    SQ64
        ld      c,0
.put:   ld      hl,UBRD
        call    ADDA
        ld      (hl),c
        jp      DRAWBRD
.one:   ld      a,(INBUF)
        cp      'c'
        jr      nz,.o1
        ld      hl,UBRD                 ; clear
        ld      de,UBRD + 1
        ld      bc,63
        ld      (hl),0
        ldir
        jp      DRAWBRD
.o1:    cp      'i'
        jr      nz,.o2
        call    A_NEW                   ; the initial position (the engine's own)
        ld      de,UBUF
        call    A_BOARD
        jp      DRAWBRD
.o2:    ld      c,0
        cp      'w'
        jr      z,EDITEND
        ld      c,8
        cp      'b'
        jr      z,EDITEND
.bad:   ld      hl,T_WHAT
        jp      SETSTAT
.bad1:  pop     af
        jr      .bad

; EDITEND: C = the side to move. The checks, then the engine takes the position.
EDITEND:
        ld      a,c
        ld      (EDSTM),a
        ld      hl,UBRD                 ; kings and pawns
        ld      bc,0                    ; B = white kings, C = black kings
        ld      e,0                     ; E = the square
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
.k3:    cp      1                       ; a pawn on rank 1 or 8
        jr      nz,.k4
        ld      a,e
        cp      8
        jr      c,.ill
        cp      56
        jr      nc,.ill
.k4:    inc     hl
        inc     e
        ld      a,e
        cp      64
        jr      c,.k1
        ld      a,b
        dec     a
        jr      nz,.ill
        ld      a,c
        dec     a
        jr      nz,.ill
        ld      a,(EDSTM)               ; the side not to move may not be in check: the
        xor     8                       ; position with it to move, asked for its check bit
        call    MKFEN
        ld      hl,FENBUF
        call    A_SETFEN
        jr      c,.ill
        call    A_STATE
        and     ST_CHECK
        jr      nz,.ill
        ld      a,(EDSTM)
        call    MKFEN
        ld      hl,FENBUF
        call    A_SETFEN
        jr      c,.ill
        xor     a
        ld      (EDITF),a
        ld      (OVER),a
        ld      h,a
        ld      l,a
        ld      (NPL),hl
        ld      (NMAX),hl
        ld      a,(EDSTM)
        ld      (STARTST),a
        call    MARKSOFF
        call    SYNC
        ld      (MVSTATE),a
        call    ENDTEST
        call    CLKSET
        call    DRAWBRD
        call    DRAWPAN
        jp      SHOWSTAT
.ill:   ld      hl,T_BADPOS
        jp      SETSTAT

; the main loop's variables
; (the variables DSQ .. EMPTY are main.asm's, in the BSS: 2026.3 moved them out of the program's image)
