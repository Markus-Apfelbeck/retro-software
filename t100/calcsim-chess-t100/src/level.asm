;==============================================================================
; level.asm - how long the computer thinks: averages, fixed times, tournament and whole-game controls
;
; The average manager is CalcSim Chess MSX's (program/src/avg.asm; the rule of CalcSim Chess C64's LEO V, the
; registered "avg" control of the Xaver harness): a level's seconds are an average, a single move may take up to about
; twice as long. A bank gathers the time the moves save against the average A and lends it back an eighth at a time: the
; soft limit S = A + BANK / 8, held to 3/8 A .. 13/8 A, is where the engine stops between iterations (half of it when
; move and score are stable); the hard limit, which ends an iteration, is min(2 A, 9/4 S, ASLK + L - 1/4 s), where the
; slack ASLK + L (L = A + A/16) bounds what a move may take beyond what earlier moves left. Times are ticks, 65 a second.
;==============================================================================
L_AVG     EQU 0
L_FIX     EQU 1
L_T40     EQU 2
L_GAME    EQU 3
L_INF     EQU 4
; type, the number shown, the seconds
        MACRO   LEV type, shown, secs
        DB      type, shown
        DW      secs
        ENDM
LEVTAB: LEV     L_AVG, 1, 1
        LEV     L_AVG, 2, 2
        LEV     L_AVG, 5, 5
        LEV     L_AVG, 10, 10
        LEV     L_AVG, 30, 30
        LEV     L_AVG, 60, 60
        LEV     L_FIX, 5, 5
        LEV     L_FIX, 10, 10
        LEV     L_FIX, 30, 30
        LEV     L_FIX, 60, 60
        LEV     L_FIX, 180, 180
        LEV     L_T40, 2, 7200
        LEV     L_T40, 1, 3600
        LEV     L_GAME, 60, 3600
        LEV     L_GAME, 30, 1800
        LEV     L_GAME, 10, 600
        LEV     L_GAME, 5, 300
        LEV     L_INF, 0, 0
NLEV    EQU     ($ - LEVTAB) / 4
LEVDEF  EQU     3                       ; 10 s average
        IFNDEF GCOST
        DEFINE GCOST 3                  ; quarters of a second kept back a move in a level by the game (GBUDG)
        ENDIF
        IFNDEF GFLOOR
        DEFINE GFLOOR 2                 ; ticks
        ENDIF

; LEVREC: A = a level -> B = its type, C = the number shown, HL = its seconds. Clobbers AF.
LEVREC: add     a,a
        add     a,a
        ld      hl,LEVTAB
        call    ADDA
        ld      b,(hl)
        inc     hl
        ld      c,(hl)
        inc     hl
        ld      a,(hl)
        inc     hl
        ld      h,(hl)
        ld      l,a
        ret
; LEVTYPE: the same for the level in force, A = the type
LEVTYPE:
        ld      a,(LEVEL)
        call    LEVREC
        ld      a,b
        ret

; LEVTXT: the level A in words in MSGBUF. Clobbers all registers.
LEVTXT: call    LEVREC
        ld      de,MSGBUF
        ld      l,c
        ld      h,0
        ld      a,b
        cp      L_INF
        jr      z,.inf
        cp      L_T40
        jr      z,.t40
        jr      nc,.game
        push    af
        call    NUM                     ; "10 s average", "10 s fixed"
        pop     af
        or      a
        ld      a,S_AVG
        jr      z,.end
        ld      a,S_FIX
        jr      .end
.t40:   ld      a,S_T40                 ; "40 moves in 2 h"
        ld      b,S_HOUR
        jr      .n
.game:  ld      a,S_GAME                ; "Game in 30 min"
        ld      b,S_MIN
.n:     push    bc
        push    hl
        call    STRACPY
        pop     hl
        call    NUM
        pop     bc
        ld      a,b
        jr      .end
.inf:   ld      a,S_INF
.end:   call    STRACPY
        xor     a
        ld      (de),a
        ret

; RESETCLK: both clocks to 0:00:00, or to a countdown's time, no flag; then the average's accounts. Clobbers AF, BC, HL.
RESETCLK:
        call    LEVTYPE
        di
        cp      L_T40
        jr      z,.r1
        cp      L_GAME
        jr      z,.r1
        ld      hl,0
        xor     a
        jr      .r2
.r1:    ld      a,1
.r2:    ld      (COUNTD),a
        ld      (CLKW),hl
        ld      (CLKB),hl
        ld      hl,0
        ld      (FRW),hl                ; (and FRB)
        ld      a,0FFh
        ld      (FLAGF),a
        ei
; RESETAVG: the average's accounts emptied. Clobbers HL.
RESETAVG:
        ld      hl,0
        ld      (BANK),hl
        ld      (ASLK),hl
        ret

; TCADD: after a move under "40 moves in x h": the mover's 40th, 80th ... adds the period. Clobbers AF, BC, DE, HL.
TCADD:  call    LEVTYPE
        cp      L_T40
        ret     nz
        ex      de,hl                   ; DE = the period
        ld      hl,(NPL)                ; the mover's moves: the plies, one more when the mover began, halved
        ld      a,(STARTST)
        ld      c,a
        ld      a,(USTM)
        xor     8                       ; the mover
        cp      c
        jr      nz,.t1
        inc     hl
.t1:    srl     h
        rr      l
        ld      bc,40
        ld      a,(USTM)
        push    af
        call    DIVS
        pop     af
        inc     h
        dec     h
        ret     nz
        inc     l
        dec     l
        ret     nz                      ; not a multiple of 40
        or      a                       ; (Black to move now: White moved)
        ld      hl,CLKB
        jr      z,.t2
        ld      hl,CLKW
.t2:    di
        ld      a,(hl)
        add     a,e
        ld      (hl),a
        inc     hl
        ld      a,(hl)
        adc     a,d
        ld      (hl),a
        ei
        ret

; TICKS: HL = seconds (at most 1,000) -> ticks, x 65. Clobbers AF, DE.
TICKS:  ld      d,h
        ld      e,l
        add     hl,hl
        add     hl,hl
        add     hl,hl
        add     hl,hl
        add     hl,hl
        add     hl,hl
        add     hl,de
        ret

; BUDGET: what ENG_THINK gets for this move: HL = ticks, BC = the soft limit, A = the flags. Clobbers all registers.
BUDGET: call    LEVTYPE
        cp      L_INF
        ld      a,1                     ; infinite: until SPACE
        ret     z
        ld      a,b
        or      a
        jr      nz,.b1
        call    TICKS
        jp      AVGLIM
.b1:    dec     a
        jr      z,.secs                 ; fixed: the engine uses the time (book and only moves come at once)
        cp      L_GAME - 1
        ld      a,(ENGSIDE)             ; a countdown: the time left on the engine's clock
        ld      hl,(CLKW)
        jr      nz,.b2
        or      a
        jr      z,.b21
        ld      hl,(CLKB)
.b21:   jr      GBUDG                   ; a whole game
.b2:    or      a
        jr      z,.b22
        ld      hl,(CLKB)
.b22:   push    hl                      ; 40 moves: over the moves to the control, and one
        ld      hl,(NPL)
        srl     h
        rr      l
        ld      bc,40
        call    DIVS
        ld      a,41
        sub     l
        ld      c,a
        ld      b,0
        pop     hl
.b4:    ld      de,0                    ; HL / BC
.b5:    or      a
        sbc     hl,bc
        jr      c,.b6
        inc     de
        jr      .b5
.b6:    ex      de,hl
        ld      a,h
        or      l
        jr      nz,.b7
        inc     l                       ; at least a second
.b7:    ld      de,900                  ; at most 15 minutes (ticks fit 16 bits)
        call    UMIN
.secs:  call    TICKS
        xor     a
        ret

; GBUDG: HL = the seconds left in a level by the game: HL = the engine's ticks, A = 0. The rule of CalcSim Chess ZX (its game.asm GBUDG), with this
; machine's costs. The floor of one second a move that stood here ran out of time in long games (calcsim #5491): a move also costs what lies beside its
; search. So the time of a move of the least search is kept back for every move that the record can still take, GCOST quarters of a second each, and a move
; gets GFLOOR ticks and 1/31 of what is free: ticks = 67/32 x (left - moves x GCOST / 4) + GFLOOR, 65 of them a second. Clobbers BC, DE.
GBUDG:  ex      de,hl
        ld      hl,MAXPL + 1
        ld      bc,(NPL)
        or      a
        sbc     hl,bc
        srl     h
        rr      l                       ; the program's moves still to come, at most
        ld      b,h
        ld      c,l
        DUP     GCOST - 1
        add     hl,bc
        EDUP
        srl     h
        rr      l
        srl     h
        rr      l                       ; the seconds kept back
        ex      de,hl
        or      a
        sbc     hl,de
        jr      nc,.g1
        ld      hl,0                    ; nothing free: the floor alone
.g1:    ld      d,h
        ld      e,l
        add     hl,hl
        ld      a,4
.g2:    srl     d
        rr      e
        dec     a
        jr      nz,.g2
        add     hl,de                   ; x 33/16
        srl     d
        rr      e
        add     hl,de                   ; x 67/32
        ld      de,GFLOOR
        add     hl,de
        xor     a
        ret

; HBUDGET: the same for a hint: half the level's time, at most 30 s. No book randomness, no accounts.
HBUDGET:
        call    LEVTYPE
        cp      L_FIX + 1
        jr      c,.h1
        ld      hl,20                   ; controls without seconds a move: 10 s
.h1:    ld      de,60
        call    UMIN
        call    TICKS
        srl     h
        rr      l
        ld      a,2
        ret

; AVGLIM: HL = the average A -> HL = the hard limit, BC = the soft limit, A = the flags (4: the soft stop). Clobbers DE.
AVGLIM: ld      (AVT),hl
        ld      de,(BANK)
        sra     d
        rr      e
        sra     d
        rr      e
        sra     d
        rr      e
        add     hl,de                   ; S = A + BANK / 8
        push    hl
        ld      hl,(AVT)                ; 3/8 A
        call    .half
        call    .half
        ld      d,h
        ld      e,l
        call    .half
        add     hl,de
        ex      de,hl
        pop     hl
        call    SLT
        jr      nc,.a1
        ld      h,d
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
        ex      de,hl
        pop     hl
        call    SLT
        jr      c,.a2
        ld      h,d
        ld      l,e
.a2:    ld      b,h
        ld      c,l                     ; BC = S
        add     hl,hl                   ; 9/4 S
        ld      d,b
        ld      e,c
        srl     d
        rr      e
        srl     d
        rr      e
        add     hl,de
        ex      de,hl
        ld      hl,(AVT)
        add     hl,hl                   ; 2 A
        call    UMIN
        push    hl
        call    AVL
        ld      hl,(ASLK)
        add     hl,de
        ld      de,TPS / 4
        or      a
        sbc     hl,de                   ; ASLK + L - 1/4 s: the engine looks at the clock every 64 nodes
        jp      p,.a3
        ld      hl,47                   ; (below zero: 0.7 s, as the rule has it)
.a3:    ex      de,hl
        pop     hl
        call    UMIN
        ld      a,h
        or      l
        jr      nz,.a4
        inc     hl
.a4:    ld      a,4
        ret
.half:  srl     h
        rr      l
        ret

; AVGAFT: the accounts after a searched move of an average level: BANK += A - used, ASLK = ASLK + L - used, both at most
; 16,383. Clobbers AF, BC, DE, HL.
AVGAFT: call    LEVTYPE
        or      a
        ret     nz
        ld      a,(RESB + R_KIND)
        or      a
        ret     nz                      ; a book move or an only move: no accounts
        call    TICKS
        ld      (AVT),hl
        ex      de,hl
        ld      hl,(BANK)
        call    .acc
        ld      (BANK),hl
        call    AVL
        ld      hl,(ASLK)
        call    .acc
        ld      (ASLK),hl
        ret
.acc:   add     hl,de                   ; HL + DE - the ticks used
        ld      de,(RESB + R_TICKS)
        or      a
        sbc     hl,de
        ld      de,16383
        call    SLT
        ret     c
        ex      de,hl
        ret
; AVL: DE = L = A + A/16. Clobbers AF.
AVL:    push    hl
        ld      hl,(AVT)
        ld      d,h
        ld      e,l
        ld      a,4
.l1:    srl     d
        rr      e
        dec     a
        jr      nz,.l1
        add     hl,de
        ex      de,hl
        pop     hl
        ret
; SLT: CY = HL < DE, signed. Clobbers AF.
SLT:    ld      a,h
        xor     d
        jp      m,.s1
        push    hl
        or      a
        sbc     hl,de
        pop     hl
        ret
.s1:    ld      a,h                     ; the signs differ: the negative one is the smaller
        rla
        ret
; UMIN: HL = min(HL, DE), unsigned. Clobbers AF.
UMIN:   or      a
        sbc     hl,de
        add     hl,de
        ret     c
        ex      de,hl
        ret

;------------------------------------------------------------------------------
; The statistics of the computer's searches (as CalcSim Chess MSX counts them: no book moves, no only moves)
;------------------------------------------------------------------------------
STCLR:  ld      hl,STN
        ld      b,STEND - STN
.c1:    ld      (hl),0
        inc     hl
        djnz    .c1
        ret
STACC:  ld      a,(RESB + R_KIND)
        or      a
        ret     nz
        ld      hl,(STN)
        inc     hl
        ld      (STN),hl
        ld      hl,(STDEP)
        ld      a,(RESB + R_DEPTH)
        call    ADDA
        ld      (STDEP),hl
        ld      hl,RESB + R_NODES
        ld      de,STNOD
        ld      b,4
        or      a
.a1:    ld      a,(de)
        adc     a,(hl)
        ld      (de),a
        inc     hl
        inc     de
        djnz    .a1
        ld      hl,(STTIK)
        ld      de,(RESB + R_TICKS)
        add     hl,de
        ld      (STTIK),hl
        jr      nc,.a2
        ld      hl,(STTIK + 2)
        inc     hl
        ld      (STTIK + 2),hl
.a2:    ld      hl,(STLONG)
        or      a
        sbc     hl,de
        ret     nc
        ld      (STLONG),de
        ret

; MUL32: D32 x A (below 128), by additions. DIV32: D32 / E32 -> HL (the quotient must be below 65,536; E32 0 gives
; 65,535). Clobber all main registers.
MUL32:  ld      b,a
        ld      hl,0
        ld      d,h
        ld      e,h                     ; DE HL = 0
.m1:    push    bc
        ld      bc,(D32)
        add     hl,bc
        ex      de,hl
        ld      bc,(D32 + 2)
        adc     hl,bc
        ex      de,hl
        pop     bc
        djnz    .m1
        ld      (D32),hl
        ld      (D32 + 2),de
        ret
DIV32:  ld      hl,(E32)
        ld      de,(E32 + 2)
        ld      a,h
        or      l
        or      d
        or      e
        ld      hl,0FFFFh
        ret     z
        ld      hl,0                    ; the remainder DE HL; D32 gives its bits and takes the quotient's
        ld      d,h
        ld      e,h
        ld      b,32
.d1:    push    hl
        ld      hl,D32
        sla     (hl)
        inc     hl
        rl      (hl)
        inc     hl
        rl      (hl)
        inc     hl
        rl      (hl)
        pop     hl
        adc     hl,hl
        rl      e
        rl      d
        push    bc
        push    hl
        push    de
        ld      bc,(E32)
        or      a
        sbc     hl,bc
        ex      de,hl
        ld      bc,(E32 + 2)
        sbc     hl,bc
        ex      de,hl
        jr      c,.d2
        pop     bc                      ; it fits: the difference stays
        pop     bc
        pop     bc
        ld      a,(D32)
        or      1
        ld      (D32),a
        jr      .d3
.d2:    pop     de
        pop     hl
        pop     bc
.d3:    djnz    .d1
        ld      hl,(D32)
        ret
