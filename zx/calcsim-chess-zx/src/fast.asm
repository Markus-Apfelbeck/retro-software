; fast.asm - what the 128K saves beside the search (FAST): the frame interrupt while the engine thinks, the running clock's
; seconds, and the squares that have not changed. It lies between the variables and the program, where BASIC was: the tape's
; last block brings it into the record's bank, START copies it here.

;------------------------------------------------------------------------------
; IRQ - the frame interrupt (50 Hz, IM 2 through ZXIM2), as main.asm's: on any stack, AF, BC, DE and HL only.
;
; THINKF is 0 with no search, 1 in a search and 3 in a search with nothing to do but count: no key is down or was down a frame
; ago, and the AY is silent. Then seven frames of eight count the engine's tick, the frame and the running side's part of its
; second and are done. The eighth turns the spinner; a key, or the side's whole second, takes the long way at once.
; (Bit 0 says "a search" to KPUT and CLKTICK, so SPACE and the flag stop the engine in both states.)
;------------------------------------------------------------------------------
IRQ:    push    af
        push    hl
        ld      hl,(TIMERP)             ; the engine's clock (ENG_TIMER)
        inc     (hl)
        jr      nz,.i1
        inc     hl
        inc     (hl)
.i1:    ld      hl,FRAMES
        inc     (hl)
        ld      a,(THINKF)
        cp      3
        jr      nz,.long
        ld      a,(hl)
        and     7
        jr      z,.long
        xor     a                       ; all half-rows in one read: is any key down?
        in      a,(0FEh)
        or      0E0h
        inc     a
        jr      nz,.long
        ld      hl,(FRP)
        inc     (hl)
        ld      a,(hl)
        cp      FPS
        jr      nc,.sec
        pop     hl
        pop     af
        ei
        ret
.sec:   dec     (hl)                    ; CLKTICK counts this frame itself
.long:  push    bc
        push    de
        ld      a,(SNDV)                ; the AY tone dies away, one step (about 3 dB) a frame
        or      a
        jr      z,.i2
        dec     a
        ld      (SNDV),a
        ld      e,a
        ld      a,8
        call    AYW
.i2:    ld      hl,FRDUM                ; no clock runs, unless CLKTICK comes to one
        ld      (hl),0
        ld      (FRP),hl
        call    CLKTICK
        call    KSCAN
        ld      a,(THINKF)
        or      a
        jr      z,.end
        call    SPIN
        ld      hl,SNDV
        ld      a,(KANY)
        or      (hl)
        ld      a,3
        jr      z,.set
        ld      a,1
.set:   ld      (THINKF),a
.end:   pop     de
        pop     bc
        pop     hl
        pop     af
        ei
        ret

; TICKDR: the running clock's new second on the screen. Only the two digits of the seconds are drawn, both clocks when the minute
; turns (00, or 59 where the clock counts down). From the IRQ, as DRAWCLKS. Clobbers AF, BC, DE, HL.
TICKDR: ld      a,(RUNSIDE)
        or      a
        ld      hl,(CLKW)
        ld      bc,3 * 256 + PANCOL + 12
        jr      z,.t1
        ld      hl,(CLKB)
        inc     b
.t1:    push    bc
        ld      de,CLKBUF + 7
        call    HMS
        pop     bc
        ld      hl,(CLKBUF + 12)        ; L = the tens, H = the ones
        ld      de,"0" * 256 + "0"
        or      a
        sbc     hl,de
        jp      z,DRAWCLKS
        ld      de,9 * 256 + 5
        sbc     hl,de                   ; (no carry can come in: HL was 0 or more)
        jp      z,DRAWCLKS
        ld      a,(CLKBUF + 12)
        call    PRCHAT
        inc     c
        ld      a,(CLKBUF + 13)
        jp      PRCHAT

; SAMESQ: E = the colour of square DSQ -> Z: the square stands on the screen like that already; else it is noted. All
; colours of squares have ink 0, so colour x 2 leaves four bits for the piece. Keeps DE. Clobbers AF, BC, HL.
SAMESQ: ld      a,(DSQ)
        ld      c,a
        ld      b,0
        ld      hl,UBRD
        add     hl,bc
        ld      a,e
        add     a,a
        or      (hl)
        ld      hl,SHOWN
        add     hl,bc
        cp      (hl)
        ld      (hl),a
        ret

; UNSHOW: nothing is known of the board on the screen (CLS, or the board turned). Clobbers AF, B, HL.
UNSHOW: ld      hl,SHOWN
        ld      b,65                    ; COORDS too
.u1:    ld      (hl),0
        inc     hl
        djnz    .u1
        ret
        IF GCLK
        GBUDGB                          ; the levels by the game (game.asm)
        ENDIF
