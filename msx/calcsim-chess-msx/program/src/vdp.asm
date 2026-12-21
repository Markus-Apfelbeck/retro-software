;==============================================================================
; vdp.asm - the V9938 layer: registers, commands, sprites, VRAM access
;
; Purpose. Every access to the video chip goes through these routines.
; SCREEN 7 = GRAPHIC 6: 512 x 212, 4 bits per pixel, two pixels per byte;
; page 0 (VRAM 00000h-0FFFFh) is shown, page 1 (10000h-1FFFFh, y 256-511 in
; the command engine's coordinates) holds the piece atlas and the
; save-unders.
;
; Why the command engine. The V9938 can fill (HMMV, LMMV), copy (HMMM, LMMM
; with TIMP, the transparent copy) and take pixels from the CPU (HMMC) by
; itself. The CPU sends a rectangle's 15 register bytes (R#32-R#46) and goes
; on with its own work, while the VDP moves the pixels; a 40 x 20 piece is
; one LMMM from the atlas in page 1. On a 3.58 MHz Z80 writing 400 bytes of
; pixels through port 98h would cost more than the command does, and on the
; turbo R in R800 mode the S1990 spaces VDP I/O by itself, so the same code
; is safe at either speed. The menus' highlight is an LMMV with XOR over the
; item's row: 15 register bytes instead of a redraw.
;
; Sources: Yamaha, V9938 MSX-VIDEO Technical Data Book (Hamamatsu: Nippon
; Gakki, 1985): the registers (R#0-R#23, R#32-R#46), the status registers
; (S#0, S#2: TR, CE), the commands and their timing; ASCII Corporation, MSX2
; Technical Handbook (Tokyo: ASCII, 1987), ch. 4 (the VDP, SCREEN 7's table
; addresses); Panasonic, FS-A1ST Technical Guide No. 091 (Osaka: Matsushita
; Electric Industrial, 1990) for the S1990's VDP wait.
;==============================================================================

; VREG: VDP register C = A. The caller disables interrupts (R#15 and the
; two-byte write must not be split by the interrupt routine's status read).
;   Clobbers: AF.
VREG:   out     (VDPC),a                ; the value first, then 80h + the register number
        ld      a,c
        or      80h
        out     (VDPC),a
        ret

; VSTAT2: A = S#2 (bit 7 TR, bit 0 CE). Interrupts on again afterwards.
;   Clobbers: AF.
VSTAT2: di
        ld      a,2                     ; R#15 = 2: port 99h reads S#2 ...
        out     (VDPC),a
        ld      a,8Fh
        out     (VDPC),a
        in      a,(VDPC)
        push    af
        xor     a                       ; ... and back to S#0, which the BIOS and the interrupt
        out     (VDPC),a                ; routine expect between calls
        ld      a,8Fh
        out     (VDPC),a
        pop     af
        ei
        ret

; WAITCE: until the command engine is idle.
;   Clobbers: AF.
WAITCE: call    VSTAT2
        rra
        ret     nc
        call    KLATCH                  ; keys pressed while drawing are not lost
        jr      WAITCE

;------------------------------------------------------------------------------
; VCMD: send the command block CMDB (R#32-R#46) and start the command.
;   Clobbers: AF, BC, HL.
;------------------------------------------------------------------------------
VCMD:   call    WAITCE
        di
        ld      a,32                    ; R#17 = 32, auto-increment
        ld      c,17
        call    VREG
        ld      hl,CMDB
        ld      bc,15 * 256 + VDPI      ; R#32-R#46 in one OTIR through port 9Bh: the command
        otir                            ; starts with the write of R#46
        ei
        ret

; SETDST: the block's DX = HL, DY = DE, NX = BC, NY = A, ARG = 0
;   Clobbers: AF.
SETDST: ld      (CMDB+4),hl
        ld      (CMDB+6),de
        ld      (CMDB+8),bc
        ld      (CMDB+10),a
        xor     a
        ld      (CMDB+11),a
        ld      (CMDB+13),a
        ret

; FILLH: HMMV fill (x HL and width BC even): colour FCOL. Out: command started.
;   Clobbers: AF, BC, HL.
FILLH:  call    SETDST
        ld      a,(FCOL)
FILLC:  ld      b,a                     ; (TSHOW: colour A, SETDST done)
        add     a,a                     ; HMMV writes whole bytes: the colour in both nibbles
        add     a,a
        add     a,a
        add     a,a
        or      b
        ld      (CMDB+12),a
        ld      a,0C0h                  ; HMMV: high-speed fill, two pixels a byte
        ld      (CMDB+14),a
        jp      VCMD

; FILLL: LMMV fill, pixel exact (any x, width): colour FCOL.
;   Clobbers: AF, BC, HL.
FILLL:  call    SETDST
        ld      a,(FCOL)
        ld      (CMDB+12),a
        ld      a,80h                   ; LMMV, IMP
        ld      (CMDB+14),a
        jp      VCMD

; COPYT: LMMM with TIMP: from (SX, SY) = (IX, IY) to (HL, DE), BC x A pixels.
; Source colour 0 is transparent.
;   Clobbers: AF, BC, HL.
COPYT:  call    SETDST
        ld      (CMDB+0),ix
        ld      (CMDB+2),iy
        ld      a,98h                   ; LMMM, TIMP
        ld      (CMDB+14),a
        jp      VCMD

; COPYH: HMMM byte copy (even x, width): from (IX, IY) to (HL, DE), BC x A.
;   Clobbers: AF, BC, HL.
COPYH:  call    SETDST
        ld      (CMDB+0),ix
        ld      (CMDB+2),iy
        ld      a,0D0h                  ; HMMM: high-speed byte copy (even x and width)
        ld      (CMDB+14),a
        jp      VCMD

;------------------------------------------------------------------------------
; HMMCR: HMMC from RAM: (HL, DE) = destination, BC = width (even), A = height,
; IX = source bytes (width / 2 per row).
;   Clobbers: AF, BC, HL, IX.
;------------------------------------------------------------------------------
HMMCR:  push    bc
        call    SETDST
        pop     bc
        ld      a,(ix+0)                ; HMMC takes its first byte with the command (R#44)
        inc     ix
        ld      (CMDB+12),a
        srl     b                       ; bytes per row
        rr      c
        ld      (HMBPR),bc
        ld      a,(CMDB+10)
        ld      (HMROWS),a
        ld      a,0F0h
        ld      (CMDB+14),a
        call    VCMD
        call    HMSET
        ld      bc,(HMBPR)
        dec     bc                      ; the first byte went with the command
        jr      .start
.row:   ld      bc,(HMBPR)
.start: ld      a,b
        or      c
        jr      z,.eor
.byte:  in      a,(VDPC)                ; S#2
        bit     0,a
        jr      z,.end                  ; command ended early
        rla
        jr      nc,.byte                ; TR: ready for the next byte
        ld      a,(ix+0)
        out     (VDPI),a
        inc     ix
        dec     bc
        ld      a,b
        or      c
        jr      nz,.byte
.eor:   call    HMREL                   ; let an interrupt in between rows
        call    HMSET
        ld      hl,HMROWS
        dec     (hl)
        jr      nz,.row
.end:   jp      HMREL

; HMSET: DI, R#15 = 2 (S#2 readable), R#17 = 44 without increment (R#44 by
; port 9Bh). HMREL: R#15 = 0, EI.
;   Clobbers: HMSET A; HMREL AF.
HMSET:  di
        ld      a,2
        out     (VDPC),a
        ld      a,8Fh
        out     (VDPC),a
        ld      a,44 | 80h
        out     (VDPC),a
        ld      a,17 | 80h
        out     (VDPC),a
        ret
; HMREL: R#15 = 0 (status register 0 readable again) and interrupts on (see
; HMSET above).
HMREL:  xor     a
        out     (VDPC),a
        ld      a,8Fh
        out     (VDPC),a
        ei
        ret

HMBPR:  DW      0
HMROWS: DB      0

;------------------------------------------------------------------------------
; Sprites (mode 2): the mouse pointer, two 16 x 16 sprites: 0 the white arrow,
; 1 its black outline behind it. In SCREEN 7 a sprite pixel is two screen
; pixels wide and the x coordinate counts 256 across. [MSX2 TH 4.6]
;   Clobbers: AF, BC, HL.
;------------------------------------------------------------------------------
SPRINIT:
        ld      hl,0F000h               ; patterns 0-7, two 16 x 16 shapes (tables set by VREGS)
        call    VWADDR
        ld      hl,PTRPAT
        ld      b,64
.p:     ld      a,(hl)
        out     (VDPD),a
        inc     hl
        nop                             ; a NOP between VRAM writes, the same spacing as the reads
        djnz    .p
        ld      hl,0F800h               ; colours: sprite 0 white, 1 black, 16 lines each
        call    VWADDR
        ld      b,16
.c0:    ld      a,C_WHITE
        out     (VDPD),a
        nop
        djnz    .c0
        ld      b,16
.c1:    ld      a,C_BLACK
        out     (VDPD),a
        nop
        djnz    .c1
                                        ; (falls into SPRHIDE; 2026.4: a JP here, 3 bytes, until the name
                                        ; "Xaver II" took the resident part's last byte)
; SPRHIDE: no sprites (Y = 216 ends the list in mode 2)
;   Clobbers: AF, C, HL.
SPRHIDE:
        ld      hl,0FA00h
        call    VWADDR
        ld      a,216                   ; Y = 216 ends the sprite list in mode 2: no pointer
        out     (VDPD),a
        ret

; SPRPUT: the pointer at (MSX, MSY)
; No two VRAM writes closer than 15 T-states (90 VDP clocks; one T-state of
; the 3.58 MHz Z80 is six of the VDP's 21.48 MHz): a CPU access waits for one
; of the VDP's access slots, and with sprites on in a bitmap mode the wait can
; reach 86 VDP clocks; the VDP keeps one waiting request, and a newer one
; replaces it [the V9938's VRAM access slots as measured with a logic analyser
; on a Philips NMS 8250, openmsx.org, "VDP VRAM timing"]. Until 2026.3 r3 two
; writes here followed each other at 12 T (OUT (n),A with the MSX's M1 wait:
; 72 VDP clocks), so on a real chip the pointer's attribute byte could be
; lost. A NOP now parts them (17 T), as in SPRINIT; the byte it costs came
; from a second LD A,B (A held B already).
;   Clobbers: AF, BC, HL.
SPRPUT: ld      hl,0FA00h
        call    VWADDR
        ld      hl,(MSX)
        srl     h                       ; sprite x counts 256 across the 512-pixel screen
        rr      l
        ld      c,l                     ; C = x / 2
        ld      a,(MSY)
        dec     a                       ; a sprite shows one line below its Y
        ld      b,a                     ; sprite 0: white arrow, pattern 0
        out     (VDPD),a
        ld      a,c
        out     (VDPD),a
        xor     a
        out     (VDPD),a
        nop
        out     (VDPD),a
        ld      a,b                     ; sprite 1: outline, pattern 4
        out     (VDPD),a
        ld      a,c
        out     (VDPD),a
        ld      a,4
        out     (VDPD),a
        xor     a
        out     (VDPD),a
        ld      a,216                   ; 216 after two sprites: the list ends there
        out     (VDPD),a
        ret

; VWADDR: VRAM write address HL (page 0, below 10000h); VRADDR: the same to read
;   Clobbers: AF, C.
; The two share one body since 2026.3 (2026.3): the SAN table moved to
; VRAM, and game.asm's SANADR needed the same R#14 step, so VA14A is entered from
; there too. The bytes this saved paid for the length-limit code.
VWADDR: call    VA14
        ld      a,h                     ; the high byte's top bits: 01 for writing
        and     3Fh
        or      40h
        jr      VAHI
; VRADDR: the VRAM read address HL (see VWADDR above).
VRADDR: call    VA14
        ld      a,h                     ; 00 for reading
        and     3Fh
VAHI:   out     (VDPC),a
        ei
        ret
        IF XAVERIV
; VGET: BC bytes from VRAM address HL (page 0) to DE
;   Clobbers: AF, BC, DE.
VGET:   push    bc
        call    VRADDR
        pop     bc
.l:     in      a,(VDPD)                ; 57 T from read to read
        ld      (de),a
        inc     de
        dec     bc
        ld      a,b
        or      c
        jr      nz,.l
        ret
        ENDIF
; VA14: R#14 = A16-A14 of HL (page 0: A16 = 0); VA14A: R#14 = A. Then the
; address's low byte through port 99h; the interrupts stay off until the
; caller has sent its high byte (an interrupt between the two would take the
; VDP's address latch).
;   Clobbers: AF, C.
VA14:   ld      a,h                     ; the 17-bit VRAM address: A16-A14 into R#14
        rlca
        rlca
        and     3
; VA14A: R#14 = A, then the address's low byte (see VA14 above).
VA14A:  di
        ld      c,14
        call    VREG
        ld      a,l                     ; low 8 bits
        out     (VDPC),a
        ret

; STRLOAD: CHESSSTR.BIN (the language tables, assembled for VRAM address
; STRVRAM) to VRAM through the BIOS's BDOS, in chunks through GAMEBUF; at start,
; after VDPMODE (GRAPHIC 6's interleave) and before anything shows a string.
; Without the file the program cannot say anything: it stops (black screen).
;   Clobbers: all registers (outside code is called).
STRLOAD:
        ld      hl,FCB
        ld      b,40
.cl:    ld      (hl),0
        inc     hl
        djnz    .cl
        ld      hl,STRNAM
        ld      de,FCB+1
        ld      bc,11
        ldir
        ld      a,(KANJI)               ; no Kanji ROM: CHESSSTK.BIN, the Japanese table in
        or      a                       ; half-width kana (tools/strings_kana.py)
        jr      nz,.kj
        ld      a,'K'
        ld      (FCB+8),a
.kj:    ld      de,FCB
        ld      c,0Fh
        call    BDOS
        or      a
        jr      z,.op
        di                              ; no language file: the program cannot say anything,
        halt                            ; so it stops (the disk is incomplete)
.op:    ld      hl,1
        ld      (FCB+14),hl
        dec     hl
        ld      (FCB+33),hl
        ld      (FCB+35),hl
        ld      de,GAMEBUF
        ld      c,1Ah
        call    BDOS
        ld      hl,STRVRAM
.ch:    push    hl
        ld      de,FCB
        ld      hl,ENGCHK
        ld      c,27h
        call    BDOS                    ; HL = bytes read
        ld      d,h
        ld      e,l
        pop     hl                      ; the chunk's VRAM address
        ld      a,d
        or      e
        jr      z,.x
        push    hl
        push    de
        di
        call    VWADDR
        ld      hl,GAMEBUF
.l:     ld      a,(hl)
        out     (VDPD),a
        inc     hl
        dec     de
        ld      a,d
        or      e
        jr      nz,.l
        ei
        pop     de
        pop     hl
        add     hl,de
        ld      a,d
        cp      HIGH ENGCHK             ; a full chunk: there may be more
        jr      z,.ch
.x:     ld      de,FCB
        ld      c,10h
        jp      BDOS
STRNAM: DB      "CHESSSTRBIN"

; the pointer: an arrow of our own (16 x 16 as four 8 x 8 quarters: top-left,
; bottom-left, top-right, bottom-right)
PTRPAT: ; white fill (pattern 0)
        DB      00h, 40h, 60h, 70h, 78h, 7Ch, 7Eh, 78h
        DB      58h, 0Ch, 0Ch, 06h, 00h, 00h, 00h, 00h
        DB      00h, 00h, 00h, 00h, 00h, 00h, 00h, 00h
        DB      00h, 00h, 00h, 00h, 00h, 00h, 00h, 00h
        ; black outline (pattern 4)
        DB      0C0h, 0E0h, 0F0h, 0F8h, 0FCh, 0FEh, 0FFh, 0FFh
        DB      0FCh, 0DEh, 1Eh, 0Fh, 0Fh, 06h, 00h, 00h
        DB      00h, 00h, 00h, 00h, 00h, 00h, 00h, 80h
        DB      00h, 00h, 00h, 00h, 00h, 00h, 00h, 00h
