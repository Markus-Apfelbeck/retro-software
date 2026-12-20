;==============================================================================
; stats.asm - the statistics (F6, and at the game's end)
;
; Lineage: CalcSim Chess C64 LEO II's statistics block on the C64: the result, the moves,
; the computer's average depth, its nodes per second (its searches' nodes over
; their time) and its longest decision. Counted once per decision of the
; computer, after the search (STACC in COMPMV), never inside it; book moves are
; not searches and are not counted. The block takes the move list's place in
; the panel; F6 switches between the two (STATSV).
;
; The arithmetic is 32-bit (the node sums pass 65,535 within a few moves on
; the R800), done with shifts and subtractions: the Z80 has no multiply, and
; the R800's MULUB/MULUW would serve one machine only; nothing here runs
; during a search, so the cost does not matter.
;==============================================================================

; STCLR: a new game's statistics
;   Clobbers: B, HL.
STCLR:  ld      hl,STN
        ld      b,STEND - STN
.c:     ld      (hl),0
        inc     hl
        djnz    .c
        ret

; STACC: the computer's last decision into the sums (after ENG_THINK)
;   Clobbers: AF, B, DE, HL.
STACC:  ld      a,(RESB+R_KIND)
        cp      1
        ret     z                       ; a book move is no search: it would lower the averages
        ld      hl,(STN)
        inc     hl
        ld      (STN),hl
        ld      a,(RESB+R_DEPTH)
        ld      e,a
        ld      d,0
        ld      hl,(STDEP)              ; depth sum; the average is STDEP / STN
        add     hl,de
        ld      (STDEP),hl
        ld      hl,NODESL
        ld      de,STNOD
        call    ADD32                   ; nodes, 32 bits
        ld      hl,(TICKSL)
        ld      de,(STTIK)
        add     hl,de
        ld      (STTIK),hl
        jr      nc,.t                   ; ticks, 32 bits (a long game at 60 s a move passes 65,535)
        ld      hl,(STTIK+2)
        inc     hl
        ld      (STTIK+2),hl
.t:     ld      hl,(TICKSL)
        ld      de,(STLONG)
        or      a
        sbc     hl,de
        ret     c                       ; the longest single decision, in ticks
        add     hl,de
        ld      (STLONG),hl
        ret

; ADD32: the 4-byte number at DE += the one at HL
;   Clobbers: AF, B, DE, HL.
ADD32:  ld      b,4
        or      a                       ; clear the carry: ADC chains the four bytes
.a:     ld      a,(de)
        adc     a,(hl)
        ld      (de),a
        inc     hl
        inc     de
        djnz    .a
        ret

; SETD32: D32 = HL
;   Clobbers: HL.
SETD32: ld      (D32),hl
        ld      hl,0
        ld      (D32+2),hl
        ret

; MUL32A: D32 x= A (1-255)
;   Clobbers: AF, B, DE, HL.
MUL32A: ld      hl,(D32)
        ld      (M32),hl
        ld      hl,(D32+2)
        ld      (M32+2),hl
.l:     dec     a                       ; D32 = D32 x A by A - 1 additions: A is 10, 50 or 60
        ret     z
        push    af
        ld      hl,M32
        ld      de,D32
        call    ADD32
        pop     af
        jr      .l

; DIV32: D32 = D32 / BC (BC < 8000h), HL = the remainder
;   Clobbers: AF, HL.
DIV32:  ld      hl,0                    ; restoring division, one quotient bit per round:
        ld      a,32
.l:     push    af
        push    hl
        ld      hl,D32
        sla     (hl)                    ; the dividend shifts left into HL ...
        inc     hl
        rl      (hl)
        inc     hl
        rl      (hl)
        inc     hl
        rl      (hl)
        pop     hl
        adc     hl,hl
        or      a
        sbc     hl,bc                   ; ... and HL >= BC sets the bit; BC < 8000h keeps HL's
        jr      nc,.one                 ; shift from losing its top bit
        add     hl,bc
        jr      .n
.one:   ld      a,(D32)
        or      1
        ld      (D32),a
.n:     pop     af
        dec     a
        jr      nz,.l
        ret

; D32Q16: HL = D32, at most 65535
;   Clobbers: AF, HL.
D32Q16: ld      hl,(D32+2)
        ld      a,h
        or      l
        ld      hl,(D32)
        ret     z
        ld      hl,0FFFFh               ; saturate: the panel shows at most 65535
        ret

; DECDOT: HL (tenths) as "d.d" at DE (00h-terminated, DE at the 00h)
;   Clobbers: AF, BC, DE, HL, IX.
DECDOT: call    SETD32
        ld      bc,10                   ; tenths: D32 / 10, the remainder is the digit after the point
        call    DIV32
        push    hl
        call    D32Q16
        call    DEC16
        ld      a,'.'
        ld      (de),a
        inc     de
        pop     hl
        ld      a,l
        add     a,'0'
        ld      (de),a
        inc     de
        xor     a
        ld      (de),a
        ret

;------------------------------------------------------------------------------
; DRAWSTS: the statistics block in the move list's place
;   Clobbers: all registers (outside code is called).
;------------------------------------------------------------------------------
DRAWSTS:
        ld      a,C_PANEL
        ld      (FCOL),a
        ld      hl,L_PX
        ld      de,L_P_MOVEY
        ld      bc,L_PW
        ld      a,L_P_MOVEN * L_LINEH
        call    FILLH
        ld      hl,L_P_MOVEY
        ld      (STY),hl
; STBODY: the lines; with STPGN = 1 each goes to the PGN file as a tag (the
; score file, SCTAGS) and the result line is left out (the Result tag has it)
;   Clobbers: all registers (outside code is called).
STBODY: ld      a,(STPGN)
        or      a
        jr      nz,.mv
        ; the result
        ld      a,(OVER)
        ld      b,S_ST_PLAY
        or      a
        jr      z,.r1
        ld      b,a                     ; the length limit says why (2026.3): the
        cp      S_DRLIM                 ; status line soon shows the score file instead
        jr      z,.r1
        ld      b,S_DRAW
        cp      S_MATE
        jr      nz,.r1
        ld      a,(E_STM)               ; the side to move is mated
        or      a                       ; mated with White to move: Black wins
        ld      b,S_BWINS
        jr      z,.r1
        ld      b,S_WWINS
.r1:    ld      a,b
        ld      hl,STRB
        ld      (hl),0
        ld      b,C_FRAME
        call    STLINE
        ; moves
.mv:    ld      hl,(GPLY)
        inc     hl
        srl     h                       ; full moves started = (GPLY + 1) / 2
        rr      l
        ld      de,STRB
        call    DEC16
        ld      a,S_ST_MOVES
        call    STLINE0
        ; average depth (tenths)
        call    STNONE
        ld      hl,(STN)
        ld      a,h
        or      l
        jr      z,.d1
        push    hl
        ld      hl,(STDEP)
        call    SETD32
        ld      a,10                    ; x 10 before the division: one decimal place
        call    MUL32A
        pop     bc
        call    DIV32
        call    D32Q16
        ld      de,STRB
        call    DECDOT
.d1:    ld      a,S_ST_DEPTH
        call    STLINE0
        ; nodes per second: the sums halved until the ticks fit 15 bits
        call    STNONE
        ld      hl,(STNOD)
        ld      (D32),hl
        ld      hl,(STNOD+2)
        ld      (D32+2),hl
        ld      hl,(STTIK)
        ld      (T32),hl
        ld      hl,(STTIK+2)
        ld      (T32+2),hl
.n1:    ld      hl,(T32+2)
        ld      a,h
        or      l
        jr      nz,.n2
        ld      a,(T32+1)
        bit     7,a                     ; DIV32 needs the divisor below 8000h; halving both sums
        jr      z,.n3
.n2:    ld      hl,T32 + 3              ; keeps their ratio
        call    SHR32
        ld      hl,D32 + 3
        call    SHR32
        jr      .n1
.n3:    ld      bc,(T32)
        ld      a,b
        or      c
        jr      z,.n4
        push    bc
        ld      a,(HZ)
        call    MUL32A                  ; nodes x frames per second / ticks = nodes per second
        pop     bc
        call    DIV32
        call    D32Q16
        ld      de,STRB
        call    DEC16
.n4:    ld      a,S_ST_NPS
        call    STLINE0
        ; the longest decision (tenths of a second)
        call    STNONE
        ld      hl,(STN)
        ld      a,h
        or      l
        jr      z,.l1
        ld      hl,(STLONG)
        call    SETD32
        ld      a,10
        call    MUL32A                  ; tenths of a second: ticks x 10 / frame rate
        ld      a,(HZ)
        ld      c,a
        ld      b,0
        call    DIV32
        call    D32Q16
        ld      de,STRB
        call    DECDOT
        ld      hl,SSEC
        call    STRCPY
        xor     a
        ld      (de),a
.l1:    ld      a,S_ST_LONG
        jp      STLINE0

; STNONE: STRB = "-" (no search yet)
;   Clobbers: HL.
STNONE: ld      hl,'-'                  ; '-' and 00h in one store (L, then H)
        ld      (STRB),hl
        ret

; SHR32: the 4-byte number ending at HL (its top byte) shifted right by one
;   Clobbers: F, HL.
SHR32:  srl     (hl)
        dec     hl
        rr      (hl)
        dec     hl
        rr      (hl)
        dec     hl
        rr      (hl)
        ret

; STLINE0: one line, label A (black), value STRB right-aligned.
; STLINE: the same with the label's ink in B.
;   Clobbers: all registers (outside code is called).
STLINE0:
        ld      b,C_BLACK
; STLINE: one statistics line, label A in the ink B, the value STRB
; right-aligned (a PGN tag when the score file is written).
STLINE: push    af
        ld      a,(STPGN)
        or      a
        jr      nz,STLPGN               ; the score file's path: the line becomes a PGN tag
        call    ISJA
        ld      a,11
        jr      z,.h
        ld      a,16
.h:     ld      (STH),a
        ld      d,b
        ld      e,C_PANEL
        ld      hl,L_PW
        call    TBOX
        ld      a,4
        call    TPAD
        pop     af
        call    TSTRID
        ld      hl,STRB
        call    TWIDTH
        ld      hl,L_PW - 6             ; the value right-aligned 6 pixels from the panel's edge
        or      a
        sbc     hl,de
        call    TSETX
        ld      hl,STRB
        call    TSTR
        ld      bc,L_PX
        ld      de,(STY)
        call    TSHOW
        ld      a,(STH)                 ; next line: 12 or 16 rows down
        cp      11
        jr      nz,.n
        inc     a
.n:     ld      e,a
        ld      d,0
        ld      hl,(STY)
        add     hl,de
        ld      (STY),hl
        ret

; STLPGN: the line as a PGN tag: [<tag of label A> "<STRB>"]
;   Clobbers: all registers (outside code is called).
STLPGN: pop     af
        ld      hl,STTAGS
.f:     cp      (hl)
        inc     hl
        jr      z,.y
        inc     hl
        inc     hl
        jr      .f
.y:     ld      e,(hl)
        inc     hl
        ld      d,(hl)
        ex      de,hl
SCTVAL: call    PGNSTR
        ld      hl,STRB
        call    PGNSTR
        ld      hl,PGNTE
        jp      PGNSTR
STTAGS: DB      S_ST_MOVES
        DW      STG1
        DB      S_ST_DEPTH
        DW      STG2
        DB      S_ST_NPS
        DW      STG3
        DB      S_ST_LONG
        DW      STG4
STG1:   DB      '[Moves "', 0
STG2:   DB      '[AverageDepth "', 0
STG3:   DB      '[NodesPerSecond "', 0
STG4:   DB      '[LongestThink "', 0

; SCTAGS: the score file's extra tags: the statistics block, the level, the
; seconds each side used (PGN export format allows tags beyond the roster)
;   Clobbers: all registers (outside code is called).
SCTAGS: ld      a,1
        ld      (STPGN),a
        call    STBODY
        xor     a
        ld      (STPGN),a
        ld      a,(LEVEL)
        ld      l,a
        ld      h,0
        ld      bc,STG5
        call    .num
        ld      hl,(CLKW)
        ld      bc,STG6
        call    .num
        ld      hl,(CLKB)
        ld      bc,STG7
.num:   ld      de,STRB
        call    DEC16
        ld      h,b
        ld      l,c
        jp      SCTVAL
STG5:   DB      '[Level "', 0
STG6:   DB      '[WhiteSeconds "', 0
STG7:   DB      '[BlackSeconds "', 0

STY:    DW      0
STH:    DB      0
