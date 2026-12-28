;==============================================================================
; decide.asm - time by the state of the game, and the network's scale and margin by the level (from 2026.10 on)
;
; 1. The clock. After two searched moves in a row whose value stood at -A or below, or at +B or above, a move gets a quarter of the level: the
;    game is decided, and the time goes to the games that are not. The level and what a move adds to its bound (AVL) are larger for it (DECLEV), as far
;    as the longest games allow. The rule in the wording that all of CalcSim Chess shares: "Before a search: if LOST = 2 or WON = 2, and at least
;    one pawn of either colour stands on the board, the soft limit is a quarter of the level. Without a pawn on the board the limits are those of
;    any other move. The counters and the account go on counting in both cases." (Without the pawns' part bishop and knight mated less often.)
; 2. The scale. The network's output weighs less and is asked for in a wider margin where a move sees enough positions: from the 10 s level on the
;    Z80, from 5 s on the R800. At 1 and 2 s that lost games. The engine is one file; NSWTAB (gen/switch.inc, made by tools/switch.py from two
;    builds of it) lists the bytes that differ, and the limits A and B, which are in the engine's centipawns and so belong to the scale.
; Both only with the network (RTST 3): Xaver IV, for 64 KB, was not matched with them and plays by its old clock.
;==============================================================================

; The clock's numbers, a processor each. One rule serves both; the limits A and B stand in tools/switch.py, because they go with the scale.
Z80SW   EQU     4                       ; the first level with the wider scale and margin, as LEVSEC's index: 10 s
R800SW  EQU     3                       ; ... 5 s
Z80REST EQU     11                      ; what a move takes beside its search, in ticks: half the picture rate and this (36 at 50 Hz, 41 at 60)
R8REST  EQU     21                      ; ... the R800, always 60 Hz
        ASSERT  R800SW = Z80SW - 1      ; (NETSET counts one down)

; LVTSET: LVTICKS for a search: before it, the bytes of the level that is played now.
;   Out: LVTICKS's. Clobbers: AF, BC, DE, HL.
LVTSET: call    NETSET
        jp      LVTICKS

; NETSET: scale, margin and limits for LEVEL on the processor in use. Every search comes by here, so a change of the level, of the CPU (F10) or
; another engine file needs nothing else.
;   Clobbers: AF, BC, DE, HL.
NETSET: call    NETON
        ret     nz
        ld      c,Z80SW
        ld      a,(CPUM)
        dec     a                       ; 1 and 2 are the R800, 0 the Z80, 0FFh an MSX2
        cp      2
        jr      nc,.z80
        dec     c                       ; R800SW
.z80:   ld      a,(LEVEL)
        cp      c                       ; CY: below it, the first value of each entry
        sbc     a,a
        ld      c,a
        ld      hl,NSWTAB
        ld      b,NSWN
.p:     ld      e,(hl)
        inc     hl
        ld      d,(hl)
        inc     hl
        ld      a,(hl)
        inc     hl
        bit     0,c
        jr      nz,.w
        ld      a,(hl)
.w:     inc     hl
        ld      (de),a
        djnz    .p
        ret

; NETON: Z: the engine plays with the network. Clobbers: AF.
NETON:  ld      a,(RTST)
        cp      3
        ret

; DECLEV: HL = the level's ticks S -> the engine's: S + S / 16 for what decided games leave, less the ticks that a move takes beside its search, from
; the player's last key to the answer in the record (drawing, the glide): measured over whole games .69 s on an MSX2, .63 s on a turbo R's Z80, .36 s on its
; R800. So the seconds of a level's name are those of the player's watch.
;   Clobbers: AF, DE.
DECLEV: call    NETON
        ret     nz
        call    SLOW1
        ret     z                       ; the full second
        ld      d,h
        ld      e,l
        call    AVE
        srl     h
        rr      l
        add     hl,de
        ld      a,(HZ)
        srl     a
        add     a,Z80REST
        ld      e,a
        ld      d,0
        ld      a,(CPUM)
        dec     a
        cp      2
        jr      nc,.z80
        ld      e,R8REST
.z80:   or      a
        sbc     hl,de
        ret

; SLOW1: Z: the 1 s level on a Z80. Its search keeps the whole second, since .3 s would be left of it: the level's text names the measured time instead.
;   Clobbers: AF.
SLOW1:  ld      a,(CPUM)
        dec     a
        cp      2
        ret     c                       ; (NZ) the R800
        ld      a,(LEVEL)
        dec     a
        ret

; DECSOFT: HL = the soft limit; a quarter of the level instead when the game is decided and a pawn is there
;   Clobbers: AF, DE.
DECSOFT:
        ld      de,(AVST)
        ld      a,d
        or      e
        and     2                       ; LOST or WON at 2
        ret     z
        ld      de,UBRD
.s:     bit     3,e                     ; (the right halves are not the board's)
        jr      nz,.n
        ld      a,(de)
        dec     a
        and     7                       ; 1 and 9 are the pawns
        jr      z,.q
.n:     inc     e
        jp      p,.s
        ret
.q:     ld      hl,(AVT)
        jp      AVQ

; DECAFT: after a searched move: its value into LOST (AVST) and WON (AVST + 1), each 0 to 2
;   Clobbers: AF, DE, HL.
DECAFT: call    NETON
        ret     nz
        ld      de,(RESB+R_SCORE)       ; the view of the side that moved, 8000h = level
DLOST:  ld      hl,8000h                ; (NSWTAB) 8000h - A: NC down from it
        or      a
        sbc     hl,de
        ccf
        ld      hl,AVST
        call    DECNT
DWON:   ld      hl,8000h                ; (NSWTAB) 8000h + B - 1: CY above it
        or      a
        sbc     hl,de
        ld      hl,AVST + 1
DECNT:  jr      c,.one                  ; CY: one more at HL, at most 2; NC: none
        ld      (hl),0
        ret
.one:   bit     1,(hl)
        ret     nz
        inc     (hl)
        ret

        INCLUDE "gen/switch.inc"
