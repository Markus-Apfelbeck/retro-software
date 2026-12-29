;==============================================================================
; game.asm - the game: the record, a move played, the computer's move, the keys. Nothing here runs in the tick.
; The flow descends from CalcSim Chess ZX Spectrum's game.asm.
;==============================================================================

;------------------------------------------------------------------------------
; NEWGAME - the start position; the user plays White, the level stays
;------------------------------------------------------------------------------
NEWGAME:
        call    A_NEW
        xor     a
        ld      (STFEN),a
        ld      (STARTST),a
        ld      (TWOPL),a
        ld      (FLIP),a
        ld      a,8
        ld      (ENGSIDE),a
        ld      hl,0
        ld      (NPL),hl
        ld      (NMAX),hl
        call    STCLR
        call    RESETCLK
; FRESH: a position has just been set (NPL, NMAX, STARTST are the caller's): no marks, the state, the whole screen.
FRESH:  call    MARKSOFF
        call    SYNC
        call    ENDTEST
        call    CLKSET
; REDRAW: board and panel
REDRAW: call    DRAWBRD
; DRAWPAN: the panel of the game
DRAWPAN:
        ld      b,P_NAME
        ld      e,YELLOW
        ld      hl,T_PNAME
        call    PROW
        ld      b,P_ENG
        ld      e,CYAN
        ld      hl,(ENAME)
        call    PROW
        ld      bc,(P_ENG + 1) * 256 + P_ENG + 1
        call    PBLANK
        ld      a,1
        ld      (CLKVIS),a
        ld      a,3
        ld      (CLKDRT),a              ; (the tick draws the clocks)
        ld      a,(LEVEL)
        call    LEVTXT
        ld      b,P_LEV
        ld      e,CYAN
        ld      hl,MSGBUF
        call    PROW
        ld      bc,(P_LEV + 1) * 256 + P_LEV + 1
        call    PBLANK
        call    DRAWLIST
        ld      bc,(P_LIST + LISTN) * 256 + P_STAT - 1
        call    PBLANK
        call    SHOWSTAT
        call    SHOWINFO
        call    DRAWIN
        ld      b,P_KEYS
        ld      a,S_K1
        ld      e,CYAN
        call    PROWS
        ld      b,P_KEYS + 1
        ld      a,S_K2
        ld      e,CYAN
        call    PROWS
        ld      b,P_KEYS + 2
        ld      a,S_K3
        ld      e,CYAN
        jp      PROWS

; MARKSOFF: no last move, cursor, taken piece, hint, typed move or search to show. Clobbers AF, HL.
MARKSOFF:
        ld      hl,0FFFFh
        ld      (LASTFR),hl
        ld      (HINTFR),hl
        ld      a,l
        ld      (CURSQ),a
        ld      (SELSQ),a
        xor     a
        ld      (INLEN),a
        ld      (INFON),a
        ret

;------------------------------------------------------------------------------
; The move list: the last eight full moves, "12 Ng1-f3  Nb8-c6"
;------------------------------------------------------------------------------
DRAWLIST:
        ld      hl,(NPL)                ; the rows used: (plies + 1 when Black began, rounded up) / 2
        ld      a,(STARTST)
        or      a
        jr      z,.l0
        inc     hl
.l0:    inc     hl
        srl     h
        rr      l
        ld      de,LISTN
        or      a
        sbc     hl,de
        jr      nc,.l1
        ld      hl,0
.l1:    ld      b,P_LIST                ; HL = the first full move shown (from 0)
.l2:    push    bc
        push    hl
        call    LISTROW
        pop     hl
        pop     bc
        push    bc
        push    hl
        ld      hl,MSGBUF
        ld      e,WHITE
        call    PROW
        pop     hl
        pop     bc
        inc     hl
        inc     b
        ld      a,b
        cp      P_LIST + LISTN
        jr      c,.l2
        ret
; LISTROW: the full move HL (from 0) as text in MSGBUF
LISTROW:
        ld      de,MSGBUF
        push    hl
        add     hl,hl                   ; its first ply: 2 HL, less one when Black began
        ld      a,(STARTST)
        or      a
        jr      z,.p1
        ld      a,h
        or      l
        jr      nz,.p0
        ld      hl,(NPL)                ; move 1 with Black to begin: no White move in it
        ld      a,h
        or      l
        pop     hl
        jr      z,.none
        call    .num
        ld      hl,T_DOTS
        ld      b,9
        call    STRPAD
        ld      hl,0
        jr      .black
.p0:    dec     hl
.p1:    ex      (sp),hl                 ; HL = the full move, the ply on the stack
        ex      de,hl
        ex      (sp),hl                 ; HL = the ply
        push    hl
        ld      bc,(NPL)
        or      a
        sbc     hl,bc
        pop     hl
        jr      nc,.none1               ; not played: an empty row
        ex      (sp),hl
        ex      de,hl                   ; HL = the full move, DE = MSGBUF, the ply on the stack
        call    .num
        pop     hl
        push    hl
        push    de
        call    MVTXT
        pop     hl                      ; blanks up to nine characters
        ld      bc,9
        add     hl,bc
.p2:    ld      a,l
        cp      e
        jr      z,.p3
        ld      a,' '
        ld      (de),a
        inc     de
        jr      .p2
.p3:    pop     hl
        inc     hl
.black: push    hl
        ld      bc,(NPL)
        or      a
        sbc     hl,bc
        pop     hl
        call    c,MVTXT
        xor     a
        ld      (de),a
        ret
.none1: pop     hl                      ; (the saved MSGBUF)
.none:  xor     a
        ld      (MSGBUF),a
        ret
.num:   inc     hl                      ; HL + 1 in three characters and a blank at DE
        ld      a,' '
        ld      bc,100
        push    hl
        or      a
        sbc     hl,bc
        pop     hl
        jr      nc,.n1
        ld      (de),a
        inc     de
        ld      bc,10
        push    hl
        or      a
        sbc     hl,bc
        pop     hl
        jr      nc,.n1
        ld      (de),a
        inc     de
.n1:    call    NUM
        ld      a,' '
        ld      (de),a
        inc     de
        ret

; MVTXT: ply HL in long algebraic notation at DE ("Ng1-f3", "e5xd6", "e7-e8=Q+", "O-O-O"), at most 8 characters.
; Clobbers AF, BC, HL; DE after the text.
MVTXT:  ld      bc,RECF
        add     hl,bc
        ld      a,(hl)
        ld      (MVF),a
        ld      bc,RECT - RECF
        add     hl,bc
        ld      a,(hl)
        ld      (MVT),a
        add     hl,bc                   ; (the planes are equally far apart)
        ld      a,(hl)
        ld      (MVI),a
        ASSERT  RECI - RECT == RECT - RECF
        bit     6,a
        jr      z,.m1
        ld      hl,T_OO                 ; castling, by the king's direction
        ld      a,(MVT)
        and     7
        cp      4
        jr      nc,.c1
        ld      hl,T_OOO
.c1:    call    STRCPY
        jr      .chk
.m1:    rrca
        rrca
        rrca
        and     7
        cp      1
        call    nz,PLETTER              ; (a pawn has no letter)
        ld      a,(MVF)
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
; PLETTER: the letter of piece type A at DE. Clobbers AF, HL.
PLETTER:
        push    af
        ld      a,S_PLET
        call    STRA
        pop     af
        call    ADDA
        ld      a,(hl)
        ld      (de),a
        inc     de
        ret

;------------------------------------------------------------------------------
; PLAYMV - play a move: B = from, C = to (0x88), D = the promotion piece or 0. Out: CY = illegal, nothing changed.
; Record, clocks, screen and OVER follow. With REPLAY = 1 the record beyond it is kept (the key '+').
; Clobbers all registers.
;------------------------------------------------------------------------------
PLAYMV: ld      (MVT),bc                ; (MVT = C, MVP = B: put right below)
        ld      a,b
        ld      (MVF),a
        ld      a,d
        ld      (MVP),a
        ld      a,b                     ; the piece and the victim, from the program's copy
        push    bc
        call    SQ64
        ld      hl,UBRD
        call    ADDA
        ld      a,(hl)
        and     7
        ld      (MVPC),a
        pop     bc
        ld      a,c
        push    bc
        call    SQ64
        ld      hl,UBRD
        call    ADDA
        ld      a,(hl)
        ld      (MVCAP),a
        pop     bc
        ld      a,(MVP)
        ld      d,a
        call    A_PLAY
        ret     c
        ld      a,(MVF)
        ld      b,a
        ld      a,(MVT)
        ld      c,a
        ld      e,0                     ; E = the third byte
        ld      a,(MVPC)
        cp      1
        jr      nz,.r2
        ld      a,b                     ; a pawn that changes its file captures, e.p. included
        xor     c
        and     7
        jr      z,.r1
        ld      a,80h
        ld      (MVCAP),a
.r1:    ld      a,c
        and     70h
        jr      z,.pr
        cp      70h
        jr      nz,.r3
.pr:    ld      a,(MVP)                 ; the last rank: the queen unless another piece was asked for
        or      a
        jr      nz,.pr1
        ld      a,7
.pr1:   ld      e,a
        jr      .r3
.r2:    cp      3                       ; a king that moves two files castles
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
.r4:    ld      hl,(NPL)
        ld      de,RECF
        add     hl,de
        ld      (hl),b
        ld      de,RECT - RECF
        add     hl,de
        ld      (hl),c
        push    hl                      ; (its 'to', for the check marks)
        add     hl,de
        ld      a,(MVI)
        ld      (hl),a
        ld      hl,(NPL)
        inc     hl
        ld      (NPL),hl
        ld      a,(REPLAY)
        or      a
        jr      nz,.r5
        ld      (NMAX),hl
.r5:    ld      hl,0FFFFh               ; the hint is spent
        ld      (HINTFR),hl
        call    SYNC
        pop     hl
        bit     0,a                     ; ST_CHECK
        jr      z,.r6
        set     7,(hl)
.r6:    and     ST_MATE
        jr      z,.r7
        set     3,(hl)
.r7:    ld      a,(MVF)
        call    SQ64
        ld      (LASTFR),a
        ld      a,(MVT)
        call    SQ64
        ld      (LASTTO),a
        call    TCADD
        call    ENDTEST
        call    CLKSET
        call    DRAWCHG
        call    DRAWLIST
        or      a
        ret

; DRAWCHG: the squares whose picture may have changed: those that differ from what was drawn last. SHOWN keeps, for
; every square, the piece and a checksum of its marks. Clobbers all registers.
DRAWCHG:
        xor     a
.d1:    push    af
        ld      c,a
        call    SQSTATE
        ld      hl,SHOWN
        ld      a,c
        call    ADDA
        ld      a,b
        cp      (hl)
        ld      a,c
        call    nz,DRAWSQ
        pop     af
        inc     a
        cp      64
        jr      c,.d1
        ret
; SQSTATE: C = a square -> B = what it shows: the piece, 10h a last-move mark, 20h check, 40h taken or hint, 80h cursor.
; Clobbers AF, HL. Keeps C.
SQSTATE:
        ld      a,c
        ld      hl,UBRD
        call    ADDA
        ld      b,(hl)
        ld      a,c
        ld      hl,LASTFR
        cp      (hl)
        jr      z,.s1
        inc     hl
        cp      (hl)
        jr      nz,.s2
.s1:    set     4,b
.s2:    ld      hl,CHKSQ
        cp      (hl)
        jr      nz,.s3
        set     5,b
.s3:    ld      hl,HINTFR
        cp      (hl)
        jr      z,.s4
        inc     hl
        cp      (hl)
        jr      z,.s4
        ld      hl,SELSQ
        cp      (hl)
        jr      nz,.s5
.s4:    set     6,b
.s5:    ld      hl,CURSQ
        cp      (hl)
        ret     nz
        set     7,b
        ret

; ENDTEST: OVER from ENG_STATE's bits (MVSTATE) in python-chess's order: mate, stalemate, too little material,
; threefold, fifty moves; then the record's length. OVER is set here and nowhere else but for time. Clobbers AF, DE, HL.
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
        ld      hl,(NPL)
        ld      de,MAXPL
        or      a
        sbc     hl,de
        ld      l,E_LIMIT
        jr      nc,.e1
        ld      l,0
.e1:    ld      a,l
        ld      (OVER),a
        ret

; CLKSET: the clock of the side to move runs, none once the game is over; both are drawn. Clobbers AF.
CLKSET: ld      a,(OVER)
        or      a
        ld      a,0FFh
        jr      nz,.c1
        ld      a,(USTM)
.c1:    ld      (RUNSIDE),a
        ld      a,3
        ld      (CLKDRT),a
        ret

;------------------------------------------------------------------------------
; THINKGO - the only call of ENG_THINK in the program
;
; The engine (up to Xaver III.1) does not test for an empty move list: asked to search a mate or a stalemate it takes
; old bytes for moves. So it is never asked: OVER is tested, and the engine is asked for the state of its own position
; at this very moment, whatever the program believes.
;   In:   HL = ticks, DE = a node budget or 0, BC = the soft limit, A = ENG_THINK's flags.
;   Out:  CY = no search: the game is over (OVER and the state are right now); else the result in RESB.
;   Clobbers all registers.
;------------------------------------------------------------------------------
THINKGO:
        push    af
        push    bc
        push    de
        push    hl
        call    A_STATE
        ld      (MVSTATE),a
        and     ST_MATE | ST_STALE
        ld      hl,OVER
        or      (hl)
        pop     hl
        pop     de
        pop     bc
        jr      nz,.no
        ld      a,(USTM)                ; the score is that side's view, also when the move has been played
        ld      (RESSTM),a
        ld      a,1
        ld      (THINKF),a
        pop     af
        call    A_THINK
        xor     a
        ld      (THINKF),a
        ld      de,RESB
        ld      bc,R_SIZE
        ldir
        inc     a
        ld      (INFON),a
        ld      hl,K1                   ; the keyboard was not read meanwhile: a key held now (SPACE) is not a new one
        ld      b,24
.k1:    ld      (hl),0FFh
        inc     hl
        djnz    .k1
        call    KFLUSH
        or      a
        ret
.no:    pop     af
        call    ENDTEST
        call    CLKSET
        scf
        ret

;------------------------------------------------------------------------------
; COMPMV - the computer's move
;------------------------------------------------------------------------------
COMPMV: ld      a,S_THINK
        ld      e,S_NOWKEY
        call    MSG2
        call    BUDGET
        ld      de,0
        call    THINKGO
        jp      c,SHOWSTAT
        call    AVGAFT
        call    STACC
        ld      a,(FLAGF)               ; its time ran out in the search: lost
        ld      hl,ENGSIDE
        cp      (hl)
        jr      z,TIMEOUT
        ld      hl,RESB + R_BEST
        ld      b,(hl)
        inc     hl
        ld      c,(hl)
        inc     hl
        ld      a,(hl)
        and     7
        ld      d,a
        xor     a
        ld      (REPLAY),a
        call    PLAYMV
        ld      hl,8E06h                ; 879 Hz, 0.1 s
        call    BEEP
        call    SHOWINFO
        jp      SHOWSTAT
TIMEOUT:
        ld      a,E_TIME
        ld      (OVER),a
        call    CLKSET
        jp      SHOWSTAT

; CBTHINK: the engine's callback after each depth (IX = the result; interrupts on, the engine's stack)
CBTHINK:
        jp      INFOIX

;------------------------------------------------------------------------------
; The search's rows: "Depth 5  +0.35", then the line it expects, four moves a row
;------------------------------------------------------------------------------
SHOWINFO:
        ld      ix,RESB
        ld      a,(INFON)
        or      a
        jr      nz,INFOIX
        ld      bc,P_INFO * 256 + P_INFO + 2
        jp      PBLANK
; INFOIX: from the result block at IX. Clobbers AF, BC, DE, HL.
INFOIX: ld      de,MSGBUF
        ld      a,(ix + R_KIND)
        or      a
        jr      z,.k0
        dec     a
        ld      a,S_BOOK
        jr      z,.k1
        ld      a,S_ONLY
.k1:    call    STRACPY
        xor     a
        ld      (de),a
        call    .line1
        ld      bc,(P_INFO + 1) * 256 + P_INFO + 2
        jp      PBLANK
.k0:    ld      a,S_DEPTH
        call    STRACPY
        ld      l,(ix + R_DEPTH)
        ld      h,0
        call    NUM
        ld      a,' '
        ld      (de),a
        inc     de
        ld      (de),a
        inc     de
        call    SCTXT
        xor     a
        ld      (de),a
        call    .line1
        push    ix                      ; the expected moves
        pop     hl
        ld      bc,R_PV
        add     hl,bc
        ld      c,(ix + R_PVN)          ; C = moves left
        ld      b,P_INFO + 1
.r1:    push    bc
        ld      de,MSGBUF
        ld      b,4
.r2:    ld      a,c
        or      a
        jr      z,.r3
        dec     c
        push    bc
        ld      a,(hl)
        call    SQ64
        call    SQTXT
        inc     hl
        ld      a,(hl)
        call    SQ64
        call    SQTXT
        inc     hl
        inc     hl
        pop     bc
        ld      a,' '
        ld      (de),a
        inc     de
        djnz    .r2
.r3:    xor     a
        ld      (de),a
        ld      a,c
        pop     bc
        ld      c,a
        push    bc
        push    hl
        ld      hl,MSGBUF
        ld      e,WHITE
        call    PROW
        pop     hl
        pop     bc
        inc     b
        ld      a,b
        cp      P_INFO + 3
        jr      c,.r1
        ret
.line1: ld      hl,MSGBUF
        ld      b,P_INFO
        ld      e,CYAN
        jp      PROW

; SCTXT: the score of the result at IX (RESSTM's search), White's view, at DE: "+0.35" pawns, "#3" White mates in 3, "#-3" Black does.
; Clobbers AF, BC, HL; DE after.
SCTXT:  ld      l,(ix + R_SCORE)        ; biased by 8000h, the view of the side to move
        ld      a,(ix + R_SCORE + 1)
        xor     80h
        ld      h,a
        ld      a,(RESSTM)
        or      a
        call    nz,NEGHL
        ld      c,'+'
        bit     7,h
        jr      z,.t1
        call    NEGHL
        ld      c,'-'
.t1:    push    de
        ld      de,19000                ; a mate: 20,000 less the plies to it (the engine's MATEL with FMFAR 1)
        or      a
        sbc     hl,de
        add     hl,de
        jr      c,.t3
        ex      de,hl
        ld      hl,20001
        or      a
        sbc     hl,de
        srl     h                       ; plies, rounded up to moves
        rr      l
        pop     de
        ld      a,'#'
        ld      (de),a
        inc     de
        ld      a,c
        cp      '-'
        jp      nz,NUM
        ld      (de),a
        inc     de
        jp      NUM
.t3:    pop     de
        ld      a,c
        ld      (de),a
        inc     de
        ld      bc,100
        call    DIVS                    ; (below 19,000: at most 189)
        push    hl
        ld      l,a
        ld      h,0
        call    NUM
        pop     hl
        ld      a,'.'
        ld      (de),a
        inc     de
        ld      a,l
        jp      TWODIG
NEGHL:  xor     a
        sub     l
        ld      l,a
        sbc     a,a
        sub     h
        ld      h,a
        ret

;------------------------------------------------------------------------------
; The status: two rows
;------------------------------------------------------------------------------
; MSG: the text A, a blank row under it. MSG2: the texts A and E. Clobbers AF, BC, DE, HL.
MSG:    ld      e,0FFh
MSG2:   push    de
        ld      b,P_STAT
        ld      e,YELLOW
        call    PROWS
        pop     de
        ld      a,e
        cp      0FFh
        ld      hl,T_NONE
        call    nz,STRA
        ld      b,P_STAT + 1
        ld      e,YELLOW
        jp      PROW

; SHOWSTAT: the state of the game in words. Clobbers all registers.
SHOWSTAT:
        ld      a,(OVER)
        or      a
        jr      z,.s1
        ld      hl,ENDTAB - 1
        call    ADDA
        ld      b,(hl)                  ; the reason
        ld      e,S_DRAW                ; and the result: only mate and time decide
        ld      a,(OVER)
        cp      E_TIME
        ld      a,(FLAGF)               ; the loser: the side whose time is up, or the mated side to move
        jr      z,.w1
        ld      a,(OVER)
        cp      E_MATE
        jr      nz,.w2
        ld      a,(USTM)
.w1:    or      a
        ld      e,S_BWINS
        jr      z,.w2
        ld      e,S_WWINS
.w2:    ld      a,b
        jr      MSG2
.s1:    ld      a,(TWOPL)
        or      a
        ld      b,S_YOURMOVE
        jr      z,.s3
        ld      b,S_WMOVE
        ld      a,(USTM)
        or      a
        jr      z,.s3
        ld      b,S_BMOVE
.s3:    ld      e,0FFh
        ld      a,(CHKSQ)
        cp      64
        jr      nc,.s4
        ld      e,S_CHECK
.s4:    ld      a,b
        jr      MSG2
ENDTAB: DB      S_MATE, S_STALE, S_REP, S_FIFTY, S_INSUF, S_TIME, S_LIMIT

; DRAWIN: the typed move, "> e2e4_". Clobbers all main registers.
DRAWIN: ld      de,MSGBUF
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
        ld      hl,MSGBUF
        ld      b,P_IN
        ld      e,WHITE
        jp      PROW

;------------------------------------------------------------------------------
; MAINLP - the computer moves when it is its turn; otherwise a key is waited for and handled
;------------------------------------------------------------------------------
MAINLP: ld      sp,STKTOP
        ld      hl,MAINLP
        push    hl                      ; every handler returns here
        ld      a,(OVER)
        ld      hl,TWOPL
        or      (hl)
        jr      nz,.h
        ld      a,(USTM)
        ld      hl,ENGSIDE
        cp      (hl)
        jp      z,COMPMV
.h:     ld      a,(OVER)                ; a key, or the user's flag
        or      a
        jr      nz,.k
        ld      a,(FLAGF)
        cp      0FFh
        jp      nz,TIMEOUT
.k:     call    KEYQ
        jr      nz,HANDLE
        halt
        jr      .h

;------------------------------------------------------------------------------
; HANDLE - A = a key
;------------------------------------------------------------------------------
HANDLE: ld      hl,KEYTAB
        ld      b,a
.h1:    ld      a,(hl)
        or      a
        jr      z,TYPED
        inc     hl
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        inc     hl
        cp      b
        jr      nz,.h1
        ex      de,hl
        ld      a,b
        jp      (hl)
KEYTAB: DB      K_LEFT
        DW      CURSOR
        DB      K_RIGHT
        DW      CURSOR
        DB      K_UP
        DW      CURSOR
        DB      K_DOWN
        DW      CURSOR
        DB      ' '
        DW      TAKEPUT
        DB      K_RET
        DW      ONRET
        DB      K_ESC
        DW      CANCEL
        DB      K_DEL
        DW      RUBOUT
        DB      '?'
        DW      HINT
        DB      '-'
        DW      GOBACK
        DB      '+'
        DW      GOFWD
        DB      's'
        DW      SETUP
        DB      'w'
        DW      WRITEG
        DB      'l'
        DW      LOADG
        DB      'v'
        DW      OTHERPIC
        DB      't'
        DW      LANGPAGE
        DB      K_PF1
        DW      COMPSIDE
        DB      K_PF1 + 1
        DW      TWOPLAY
        DB      K_PF1 + 2
        DW      TURN
        DB      K_PF1 + 3
        DW      SOUNDSW
        DB      K_PF1 + 4
        DW      LEVPAGE
        DB      K_PF1 + 5
        DW      STATPAGE
        DB      K_PF1 + 6
        DW      NEWQ
        DB      K_PF1 + 7
        DW      HELPPAGE
        DB      0

; TYPED: B = another key: a-h and 1-8 in turn make a move; everything else is ignored
TYPED:  ld      a,b
        cp      'A'                     ; SHIFT does not matter here
        jr      c,.t0
        cp      'Z' + 1
        jr      nc,.t0
        add     a,20h
        ld      b,a
        cp      'i'                     ; and a command with SHIFT is the command
        jr      nc,HANDLE
.t0:    ld      a,(INLEN)
        rrca
        ld      a,b
        jr      c,.dig
        sub     'a'
        jr      .t1
.dig:   sub     '1'
.t1:    cp      8
        ret     nc
        ld      hl,INBUF
        ld      a,(INLEN)
        call    ADDA
        ld      (hl),b
        ld      hl,INLEN
        inc     (hl)
        ld      a,(hl)
        cp      4
        jp      c,DRAWIN
        call    DRAWIN
        ld      hl,INBUF
        call    PSQ
        ld      b,a
        call    PSQ
        ld      c,a
        xor     a
        ld      (INLEN),a
        call    PLAYUI
        jp      DRAWIN
; PSQ: "e4" at HL -> A = the 0x88 square, HL + 2. Clobbers E.
PSQ:    ld      a,(hl)
        sub     'a'
        ld      e,a
        inc     hl
        ld      a,(hl)
        sub     '1'
        rlca
        rlca
        rlca
        rlca
        or      e
        inc     hl
        ret

; RUBOUT: the last typed character goes; CANCEL: the typed move, the taken piece and the hint
RUBOUT: ld      hl,INLEN
        ld      a,(hl)
        or      a
        ret     z
        dec     (hl)
        jp      DRAWIN
CANCEL: xor     a
        ld      (INLEN),a
        call    SELOFF
        call    HINTOFF
        call    DRAWIN
        jp      SHOWSTAT
SELOFF: ld      a,0FFh
        ld      hl,SELSQ
        jp      MARKSQ
HINTOFF:
        ld      a,0FFh
        ld      hl,HINTFR
        call    MARKSQ
        ld      a,0FFh
        ld      hl,HINTTO
        jp      MARKSQ

; ONRET: RETURN plays the hint shown, else takes and puts down as SPACE does
ONRET:  ld      a,(HINTFR)
        cp      64
        jr      nc,TAKEPUT
        ld      a,(SELSQ)
        cp      64
        jr      c,TAKEPUT
        ld      a,(HINTFR)
        call    SQ88
        ld      d,a
        ld      a,(HINTTO)
        call    SQ88
        ld      c,a
        ld      b,d
        jr      PLAYUI

; TAKEPUT: the piece under the cursor taken, or the taken one put there
TAKEPUT:
        ld      a,(CURSQ)
        cp      64
        ret     nc
        ld      a,(SELSQ)
        cp      64
        jr      c,.put
        ld      a,(OVER)
        or      a
        jp      nz,GAMEOVER
        ld      a,(CURSQ)
        ld      hl,UBRD
        call    ADDA
        ld      a,(hl)
        or      a
        jr      z,.no
        and     8
        ld      hl,USTM
        cp      (hl)
        jr      nz,.no
        ld      a,(CURSQ)
        ld      hl,SELSQ
        jp      MARKSQ
.no:    ld      a,S_NOPIECE
        jp      MSG
.put:   ld      hl,CURSQ                ; put back where it was
        cp      (hl)
        jr      z,SELOFF
        call    SQ88
        ld      d,a
        ld      a,(CURSQ)
        call    SQ88
        ld      c,a
        ld      b,d
        push    bc
        call    SELOFF
        pop     bc
; PLAYUI: the user's move B to C (0x88): its legality, the promotion piece, then PLAYMV
PLAYUI: ld      a,(OVER)
        or      a
        jr      nz,GAMEOVER
        push    bc
        call    A_LEGAL
        pop     de                      ; D = from, E = to
.p1:    ld      a,b
        or      c
        jr      z,.bad
        ld      a,(hl)
        inc     hl
        cp      d
        jr      nz,.p2
        ld      a,(hl)
        cp      e
        jr      z,.p3
.p2:    inc     hl
        inc     hl
        inc     hl
        dec     bc
        jr      .p1
.bad:   ld      hl,0F010h               ; low: not legal
        call    BEEP
        ld      a,S_ILLEGAL
        jp      MSG
.p3:    inc     hl
        ld      a,(hl)
        ld      b,d
        ld      c,e
        ld      d,0
        and     7                       ; a promotion: which piece?
        jr      z,.p4
        push    bc
        call    ASKPROM
        pop     bc
        jp      c,SHOWSTAT              ; ESC: no move
        ld      d,a
.p4:    xor     a
        ld      (REPLAY),a
        ld      (INFON),a
        call    PLAYMV
        call    SHOWINFO
        jp      SHOWSTAT
GAMEOVER:
        ld      a,S_OVER
        jp      MSG
; ASKPROM: A = the piece type asked for (RETURN: the queen), or CY (ESC). Clobbers all registers.
ASKPROM:
        ld      a,S_PROMO
        call    MSG
.a1:    call    GETKEY
        cp      K_ESC
        scf
        ret     z
        cp      K_RET
        ld      c,7
        jr      z,.a3
        cp      'A'
        jr      c,.a0
        cp      'Z' + 1
        jr      nc,.a0
        add     a,20h
.a0:    ld      b,a
        ld      a,S_PROKEY
        call    STRA
        ld      de,T_PROTYP
.a2:    ld      a,(hl)
        or      a
        jr      z,.a1
        cp      b
        ld      a,(de)
        ld      c,a
        jr      z,.a3
        inc     hl
        inc     de
        jr      .a2
.a3:    ld      a,c
        or      a
        ret
T_PROTYP: DB    7, 6, 5, 2

; CURSOR: A = an arrow; the directions are the screen's
CURSOR: ld      b,a
        ld      a,(CURSQ)
        cp      64
        jr      c,.c1
        ld      a,(FLIP)                ; first shown on e2, or on d7 with Black at the bottom
        or      a
        ld      a,12
        jr      z,.c0
        ld      a,51
.c0:    ld      hl,CURSQ
        jp      MARKSQ
.c1:    ld      c,a
        ld      a,(FLIP)
        or      a
        ld      a,b
        jr      z,.c2
        xor     1                       ; 08h <-> 09h, 0Ah <-> 0Bh
.c2:    cp      K_LEFT
        ld      b,-1
        jr      z,.side
        cp      K_RIGHT
        ld      b,1
        jr      z,.side
        cp      K_DOWN
        ld      b,-8
        jr      z,.c3
        ld      b,8
.c3:    ld      a,c
        add     a,b
        cp      64
        ret     nc
        jr      .c0
.side:  ld      a,c
        add     a,b
        ld      b,a
        xor     c
        and     38h                     ; the same rank still?
        ret     nz
        ld      a,b
        cp      64
        ret     nc
        jr      .c0

;------------------------------------------------------------------------------
; HINT - '?': the move the engine would play; half the level's time. The position does not change.
;------------------------------------------------------------------------------
HINT:   ld      a,(OVER)
        or      a
        jp      nz,GAMEOVER
        call    HINTOFF
        ld      a,S_THINK
        ld      e,S_NOWKEY
        call    MSG2
        call    HBUDGET
        ld      de,0
        call    THINKGO
        jp      c,SHOWSTAT
        ld      a,(RESB + R_BEST)
        call    SQ64
        ld      hl,HINTFR
        call    MARKSQ
        ld      a,(RESB + R_BEST + 1)
        call    SQ64
        ld      hl,HINTTO
        call    MARKSQ
        call    SHOWINFO
        ld      de,MSGBUF
        ld      a,S_HINT
        call    STRACPY
        ld      a,(HINTFR)
        call    SQTXT
        ld      a,(HINTTO)
        call    SQTXT
        xor     a
        ld      (de),a
        ld      a,S_HINTKEY
        ld      b,P_STAT + 1
        ld      e,YELLOW
        call    PROWS
        ld      hl,MSGBUF
        ld      b,P_STAT
        ld      e,YELLOW
        jp      PROW

;------------------------------------------------------------------------------
; '-' and '+': back to the user's last turn, and forward again (one ply with two players)
;------------------------------------------------------------------------------
GOBACK: ld      hl,(NPL)
        ld      a,h
        or      l
        ld      a,S_NOBACK
        jp      z,MSG
        ld      a,S_WAIT                ; (the engine plays the game again from its start)
        call    MSG
        call    .one
        ld      a,(TWOPL)
        or      a
        jr      nz,NAVEND
        ld      a,(USTM)
        ld      hl,ENGSIDE
        cp      (hl)
        jr      nz,NAVEND
        ld      hl,(NPL)
        ld      a,h
        or      l
        call    nz,.one
        jr      NAVEND
.one:   call    A_TAKEBK
        ld      hl,(NPL)
        dec     hl
        ld      (NPL),hl
        jp      SYNC
GOFWD:  call    CANFWD
        ld      a,S_NOFWD
        jp      nc,MSG
        call    FWD1
        ld      a,(TWOPL)
        or      a
        jr      nz,NAVEND
        ld      a,(USTM)
        ld      hl,ENGSIDE
        cp      (hl)
        jr      nz,NAVEND
        call    CANFWD
        call    c,FWD1
; NAVEND: the marks from the record, the state, the clocks, the screen
NAVEND: call    NAVSET
        call    DRAWCHG
        jp      DRAWPAN
; NAVSET: the same without the screen. Clobbers all registers.
NAVSET: ld      hl,(NPL)
        push    hl
        call    MARKSOFF
        pop     hl
        ld      a,h
        or      l
        jr      z,.n1
        dec     hl
        ld      de,RECF
        add     hl,de
        ld      a,(hl)
        and     77h
        call    SQ64
        ld      (LASTFR),a
        ld      de,RECT - RECF
        add     hl,de
        ld      a,(hl)
        and     77h
        call    SQ64
        ld      (LASTTO),a
.n1:    call    SYNC
        call    ENDTEST
        call    RESETAVG
        ld      a,0FFh                  ; a game lost on time goes on from here
        ld      (FLAGF),a
        jp      CLKSET
; CANFWD: CY = the record holds a move after this position. Clobbers DE, HL.
CANFWD: ld      hl,(NPL)
        ld      de,(NMAX)
        or      a
        sbc     hl,de
        ret
; FWD1: the record's next move played
FWD1:   ld      hl,(NPL)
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
        ld      a,1
        ld      (REPLAY),a
        jp      PLAYMV

;------------------------------------------------------------------------------
; PF1 the computer plays the side to move; PF2 two players; PF3 the board turned; PF4 sound; PF7 new game; V
;------------------------------------------------------------------------------
COMPSIDE:
        ld      a,(USTM)
        ld      (ENGSIDE),a
        ld      b,0                     ; the user at the bottom
        or      a
        jr      nz,.s1
        inc     b
.s1:    xor     a
        ld      (TWOPL),a
        ld      a,(FLIP)
        cp      b
        ld      a,b
        ld      (FLIP),a
        push    af
        call    SELOFF
        call    HINTOFF
        pop     af
        jp      nz,REDRAW
        jp      DRAWPAN
TWOPLAY:
        ld      a,(TWOPL)
        xor     1
        ld      (TWOPL),a
        jr      nz,.t1
        ld      a,(USTM)                ; the computer again: it takes the side not to move
        xor     8
        ld      (ENGSIDE),a
.t1:    jp      DRAWPAN
TURN:   ld      a,(FLIP)
        xor     1
        ld      (FLIP),a
        jp      DRAWBRD
SOUNDSW:
        ld      a,(SOUND)
        xor     1
        ld      (SOUND),a
        ld      a,S_SNDOFF
        jp      z,MSG
        ld      hl,8E06h
        call    BEEP
        ld      a,S_SNDON
        jp      MSG
NEWQ:   ld      hl,(NPL)                ; asked only when there is a game to lose
        ld      a,h
        or      l
        jp      z,NEWGAME
        ld      a,S_NEWQ
        call    MSG
        call    ASKYN
        jp      nz,SHOWSTAT
        jp      NEWGAME
; ASKYN: Z = yes (Y, J or RETURN). Clobbers AF, HL.
ASKYN:  call    GETKEY
        cp      K_RET
        ret     z
        and     0DFh
        cp      'Y'
        ret     z
        cp      'J'
        ret
OTHERPIC:
        ld      a,(VMODE)
        xor     VSTD | VFINE            ; 1 <-> 2
        ld      (VPREF),a
        call    SETMODE
        jp      REDRAW

T_DOTS: DB      "...", 0
T_OO:   DB      "O-O", 0
T_OOO:  DB      "O-O-O", 0
T_PNAME: DB     PANELNAME, 0              ; "CalcSim Chess 2026.3" (build.sh)
        ASSERT  $ - T_PNAME <= PANW + 1, "the program's name is wider than the panel"
