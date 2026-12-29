;==============================================================================
; start48n.asm - the start of the 48K program with the network and the title page: it runs once, in the engine's move stack, before the first move is made
;==============================================================================
START:  di
        ld      sp,STKTOP
        ld      bc,7FFDh                ; a 128K: the 48 BASIC ROM, RAM bank 0 at C000h, the normal screen. A 48K decodes no port 7FFDh
        ld      a,10h                   ;   (A0 = 1: not the ULA)
        out     (c),a
        ld      a,C_FRAME & 7
        out     (0FEh),a                ; the frame's blue border, no sound
        xor     a
        ld      hl,HIDDEN               ; the bottom third's bitmap zeroed: the variables, the record, row 16
        ld      de,HIDDEN + 1
        ld      bc,800h - 1
        ld      (hl),a
        ldir
        ld      hl,5A00h + 32 * (VISROWS - 16)      ; rows 17-23 blue on blue, for good
        ld      de,5A00h + 32 * (VISROWS - 16) + 1
        ld      bc,32 * (24 - VISROWS) - 1
        ld      (hl),C_HIDDEN
        ldir

; The machine's ROM. The engine takes the men's key bytes from 2C00h-2EFFh: their sum is compared, E = the bytes' sum with its carries, D = the
; sum of the E's with theirs. The interrupt's vector is the word at 39FFh, FFFFh, and byte 0 must be F3h (DI), the step of its JR. The 48K's ROM
; holds FFh in 3900h-3A00h throughout; the 128K's and the +2's hold it in that word alone, which is the one read as long as nothing drives the bus
; during the interrupt. Another ROM would make the engine play wrongly or stop.
ROMSUM  EQU     060CFh
ROMTAB  EQU     3900h
        ld      hl,2C00h
        ld      d,a                     ; (0)
        ld      e,a
.sum:   ld      a,(hl)
        add     a,e
        ld      e,a
        adc     a,d
        ld      d,a
        inc     hl
        ld      a,h
        cp      2Fh
        jr      nz,.sum
        ld      hl,ROMSUM
        xor     a
        sbc     hl,de
        jr      nz,.other
        ld      hl,(ROMTAB + 0FFh)
        inc     hl
        ld      a,(0)
        xor     0F3h
        or      h
        or      l
        jr      z,.rom
.other: call    CLS
        ld      bc,0700h
        ld      hl,T_ROM1
        ld      e,C_TEXT
        call    PRATA
        ld      bc,0800h
        ld      hl,T_ROM2
        call    PRATA
        ld      bc,0900h
        ld      hl,T_ROM3
        call    PRATA
        halt                            ; (interrupts off: for good)
.rom:   call    TITLEP                  ; the title page while the engine starts
        ld      a,FPS
        ld      b,2                     ; keep page 2: no segment (MACH 1)
        call    A_INIT                  ; about 0.8 s
        ld      (ENAME),hl
        ld      a,0C3h                  ; every vector is FFFFh: there a JR whose step is the ROM's first byte, back to ZXIM2, a JP IRQ
        ld      (ZXIM2),a
        ld      hl,IRQ
        ld      (ZXIM2 + 1),hl
        ld      a,18h
        ld      (0FFFFh),a
        ASSERT  ZXIM2 = 0FFF4h
        IF !FAST48
        call    A_TIMER
        ld      (TIMERP),hl
        ENDIF
        ld      hl,CBTHINK
        call    A_SETCB
        ld      a,HIGH ROMTAB
        ld      i,a
        im      2
        ld      a,0FFh
        ld      (RUNSIDE),a
        ld      (FLAGF),a
        ld      a,1
        ld      (CLKON),a
        ei
        call    TITLEN                  ; the engine's name on it, then a key
        ld      hl,MAINLP               ; (NEWGAME makes moves where this code lies: it does not come back here)
        push    hl
        jp      NEWGAME
T_ROM1:   DB "This tape needs the ROM of the", 0
T_ROM2:   DB "Spectrum 48K, and this machine", 0
T_ROM3:   DB "has another. Please reset it.", 0
T_ENGINE: DB "Engine: ", 0
        INCLUDE "texttitle.asm"
        INCLUDE "textname.asm"
        INCLUDE "titletext.asm"
T_NET:    DB " NNUE 16", 0              ; the network's 16 sums a side (textname.asm)
