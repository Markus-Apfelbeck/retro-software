;==============================================================================
; decide.asm - time by the state of the game, and the network's scale and margin by the level (from 2026.10 on)
;
; 1. The clock. After two searched moves in a row whose value stood at -A or below, or at +B or above, a move gets a quarter of the level: the
;    game is decided, and the time goes to the games that are not. The level and what a move adds to its bound (AVL) are 3.9 % larger for it, as far
;    as the longest games allow. The rule in the wording that all of CalcSim Chess shares: "Before a search: if LOST = 2 or WON = 2, and at least
;    one pawn of either colour stands on the board, the soft limit is a quarter of the level. Without a pawn on the board the limits are those of
;    any other move. The counters and the account go on counting in both cases." (Without the pawns' part bishop and knight mated less often.)
; 2. The scale. The network's output weighs less and is asked for in a wider margin where a move sees enough positions: from the 10 s level on the
;    Z80, from 5 s on the R800. At 1 and 2 s that lost games. The engine is one file; NSWTAB (gen/switch.inc, made by tools/switch.py from two
;    builds of it) lists the bytes that differ, and the limits A and B, which are in the engine's centipawns and so belong to the scale.
; Both only with the network (RTST 3): Xaver IV, for 64 KB, was not matched with them and plays by its old clock.
;==============================================================================

; LVTSET: LVTICKS for a search: before it, the bytes of the level that is played now.
;   Out: LVTICKS's. Clobbers: AF, BC, DE, HL.
LVTSET: call    NETSET
        jp      LVTICKS

; NETSET: scale, margin and limits for LEVEL on the processor in use. Every search comes by here, so a change of the level, of the CPU (F10) or
; another engine file needs nothing else.
;   Clobbers: AF, BC, DE, HL.
NETSET: call    NETON
        ret     nz
        ld      c,4                     ; the 10 s level (LEVSEC)
        ld      a,(CPUM)
        dec     a                       ; 1 and 2 are the R800, 0 the Z80, 0FFh an MSX2
        cp      2
        jr      nc,.z80
        dec     c                       ; 5 s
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

; DECLEV: HL = the level's ticks, 3.9 % (10 / 256) more of them for the rule
;   Clobbers: AF, DE.
DECLEV: call    NETON
        ret     nz
        ld      d,h
        ld      e,l
        add     hl,hl
        add     hl,hl
        add     hl,de
        add     hl,hl                   ; 10 x 3,600 at most
        ld      l,h
        ld      h,0
        add     hl,de
        ret

; DECSOFT: HL = the soft limit; a quarter of the level instead when the game is decided and a pawn is there
;   Clobbers: AF, DE.
DECSOFT:
        ld      a,(AVST)
        and     22h                     ; LOST or WON at 2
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

; DECAFT: after a searched move: its value into LOST (bits 0-1 of AVST) and WON (bits 4-5), each 0 to 2
;   Clobbers: AF, BC, DE, HL.
DECAFT: call    NETON
        ret     nz
        ld      hl,(RESB+R_SCORE)       ; the view of the side that moved, 8000h = level
        ld      a,(AVST)
        ld      c,a
DLOST:  ld      de,8000h                ; (NSWTAB) 8000h - A + 1: CY below it
        or      a
        sbc     hl,de
        add     hl,de                   ; (CY again as after the SBC)
        call    DECNT
        ld      b,a
        ld      a,c
        rrca
        rrca
        rrca
        rrca
        ld      c,a
DWON:   ld      de,8000h                ; (NSWTAB) 8000h + B: NC from it on
        or      a
        sbc     hl,de
        ccf
        call    DECNT
        rlca
        rlca
        rlca
        rlca
        or      b
        ld      (AVST),a
        ret
DECNT:  ld      a,0
        ret     nc
        ld      a,c
        and     0Fh
        cp      2
        ret     z
        inc     a
        ret

        INCLUDE "gen/switch.inc"
