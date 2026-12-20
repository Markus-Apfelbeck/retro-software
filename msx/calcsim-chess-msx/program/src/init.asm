;==============================================================================
; init.asm - the start-up code that runs once, before STRLOAD
;
; Moved out of the resident part (11 Dec 2026: page 2 had 88 bytes left): assembled
; after the piece shapes in the init-only area of the BLOAD image, which
; STRLOAD's and ENGLOAD's buffer (C000h-CFFFh) and then the game buffers reuse.
; So nothing here may be called after STRLOAD starts (main.asm START: VDPMODE,
; SYSINIT, VDPINIT, ATLAS, THSTRIP). The routines are unchanged; their
; comments and sources are as they were in sys.asm, vdp.asm, board.asm and
; engapi.asm.
;==============================================================================

;------------------------------------------------------------------------------
; SYSINIT: read the machine facts while the main ROM is in page 0.
;   Clobbers: all registers (outside code is called).
;------------------------------------------------------------------------------
SYSINIT:
        ld      hl,VARB                 ; all variables 0
        ld      de,VARB+1
        ld      bc,VAREND-VARB-1
        ld      (hl),0
        ldir
        ld      a,(ROMVER)              ; 0 MSX1, 1 MSX2, 2 MSX2+, 3 turbo R
        ld      (MSXV),a
        ld      a,(RG9SAV)              ; the BIOS's R#9: bit 1 set = 50 Hz
        and     2
        rrca
        ld      (PAL50),a
        ld      a,60
        jr      z,.hz
        ld      a,50
.hz:    ld      (HZ),a
        ld      a,(EXPTBL)              ; the main ROM sits in slot 0 on every MSX; only whether
        and     80h
        ld      (ROMSLT),a
        IFDEF   CART
        ; The cartridge edition: BASIC called CREADY (cart.asm) through H.READ with the cartridge in page 1,
        ; and CINIT left the cartridge's slot in the hook. BASIC goes back into page 1 here, so that the
        ; BIOS calls below (CHGCPU, RDSLT, EXTBIO) find the machine as Disk BASIC leaves it for BLOAD.
        ld      a,(HREAD + 1)
        ld      (CARTSL),a
        ld      a,(ROMSLT)
        ld      c,1
        call    SETSLT
        ; RAMAD0 and RAMAD1 are written by a disk ROM, which a cartridge machine may lack. The RAM for pages
        ; 0 and 1 is taken from page 2's slot instead, where the program was copied to: the memory mapper
        ; whose segment registers (FCh-FFh) the program and the engine switch, so pages 0-2 must be in its
        ; slot (on every MSX2 with a built-in mapper, one slot holds the mapper for all four pages).
        in      a,(PSLOT)
        rrca
        rrca
        rrca
        rrca
        and     3                       ; A = page 2's primary slot P
        ld      c,a
        ld      hl,EXPTBL
        add     a,l
        ld      l,a
        ld      a,(hl)
        and     80h
        jr      z,.r2
        inc     hl                      ; SLTTBL + P = EXPTBL + 4 + P
        inc     hl
        inc     hl
        inc     hl
        ld      a,(hl)
        and     30h                     ; page 2's secondary slot (bits 5-4) into bits 3-2
        rrca
        rrca
        or      80h
.r2:    or      c
        ld      (RAM0),a
        ld      (RAM1),a
        ELSE
        ld      a,(RAMAD0)
        ld      (RAM0),a
        ld      a,(RAMAD1)
        ld      (RAM1),a
        ENDIF
        ; MSX-DOS 1 or 2 (DSKCALL patches DOS 1's abort cell F1E6h only under DOS 1)? Function 6Fh gives
        ; the kernel's version in B under DOS 2; DOS 1 does not know it and leaves B as it was (0). [ASCII,
        ; MSX-DOS 2 Function Specification (1989), function 6Fh "get MSX-DOS version number"] Asked of
        ; Disk BASIC's entry itself, and only when a disk ROM hooked H.PHYD (a cartridge machine may have none).
        ld      a,(0FFA7h)
        cp      0C9h
        jr      z,.nodos
        ld      bc,006Fh
        ld      de,0
        call    0F37Dh
        ld      a,b
        cp      2
        jr      c,.nodos
        ld      a,1
        ld      (DOS2),a
.nodos:
        IFDEF   FSHIMON
        ld      hl,FSHIMS               ; the file shim into page 3 (fshim.asm), before STRLOAD
        ld      de,FSHIM                ; overwrites this init-only part
        ld      bc,FSHIME - FSHIM
        ldir
        ENDIF
        ld      a,0FFh                  ; 0FFh: no CPU choice (an MSX2 or MSX2+)
        ld      (CPUM),a
        ld      a,(MSXV)
        cp      3
        jr      c,.nocpu
        ; (12 Dec 2026) Start on the R800. With this disk the turbo R firmware takes its MSX-DOS 1
        ; compatibility path (the disk is bootable: a jump at byte 0 of its boot sector; measured on the
        ; FS-A1GT: Disk BASIC 1.0 and the turbo lamp off, Disk BASIC 2.01 and R800 with a non-bootable boot
        ; sector or no disk), and in that path it leaves the CPU on the Z80. Until then the program kept
        ; "the mode the firmware chose", so every turbo R game ran at 3.58 MHz unless the player pressed F10.
        ; CHGCPU mode 1 (R800 with the ROM in place), the mode F10 has always used (CPUSET): the engine runs
        ; from RAM and never calls the BIOS while it thinks, so the DRAM mode's ROM copy would gain nothing,
        ; and that copy takes the top 64 KB of the mapper, the segments the engine's probe allocates on a
        ; DOS 1 path (segments 4-15 on the FS-A1ST, measured). F10 still switches to the Z80.
        ld      a,81h                   ; 80h: the turbo lamp follows; 1: R800, ROM mode
        call    CHGCPU
        call    GETCPU                  ; the mode now in force (read back, not assumed)
        and     3
        ld      (CPUM),a
.nocpu: call    KJPROBE
        call    FMPROBE
        ; the default language: Japanese on a Japanese machine with a Kanji ROM,
        ; German on a German keyboard, else English (the title screen asks)
        ld      b,0
        ld      a,(ROMKB)
        and     0Fh
        cp      4                       ; ROMKB 4: a German keyboard
        jr      nz,.l1
        ld      b,1
.l1:    ld      a,(ROMID)
        and     0Fh                     ; ROMID character set 0: a Japanese machine
        jr      nz,.l2
        ld      b,2                     ; Japanese (in kana without a Kanji ROM)
.l2:    ld      a,b
        ld      (LANG),a
        ; game settings
        ld      a,3                     ; level 3 (5 s a move) at the start
        ld      (LEVEL),a
        ld      a,1
        ld      (SOUND),a
        xor     a
        ld      (FLIP),a
        ld      (ENGOK),a
        ld      (THINKF),a
        ld      hl,0
        ld      (FRAMES),hl
        ret

;------------------------------------------------------------------------------
; FMPROBE: is MSX-MUSIC there? [ASCII, MSX-Datapack vol. 2, part 3, 3.1.3,
; table 7.21 and the steps after it] Built in, its ROM holds "APRLOPLL" at
; 4018h-401Fh; an FM-PAC holds "PAC2OPLL", and its I/O ports are on only after
; bit 0 of 7FF6h is set. So every slot (each secondary slot of an expanded
; one) is read at 401Ch for "OPLL"; the first that answers sets FMOK, at 4018h
; an "A" means built in, else 7FF6h bit 0 is set. Then the YM2413 gets the
; user voice and the channels 0-2 their volume, rhythm off (registers 00h-07h,
; 0Eh, 30h-32h; DP2 3.4). Without MSX-MUSIC nothing is written.
;   Clobbers: all registers (outside code is called).
;------------------------------------------------------------------------------
FMPROBE:
        IFDEF   TMEAS
        ret                             ; the timing build skips the probe (no RDSLT calls)
        ELSE
        ld      c,0                     ; C = the primary slot
.ps:    ld      a,c
        add     a,LOW EXPTBL
        ld      l,a
        ld      h,HIGH EXPTBL
        ld      a,(hl)
        and     80h
        or      c
.ss:    ld      (FMSLT),a               ; the slot id (bit 7 expanded, bits 3-2 the secondary)
        ld      hl,401Ch
        ld      de,FMSIG
.cmp:   push    bc
        push    hl
        push    de
        ld      a,(FMSLT)
        call    RDSLT                   ; (AF, BC, DE changed)
        pop     de
        pop     hl
        pop     bc
        ex      de,hl
        cp      (hl)
        ex      de,hl
        jr      nz,.next
        inc     hl
        inc     de
        ld      a,l                     ; four bytes compared, 401Ch-401Fh
        cp      20h
        jr      nz,.cmp
        ld      a,1                     ; "OPLL" found
        ld      (FMOK),a
        ld      a,(FMSLT)
        ld      hl,4018h
        call    RDSLT
        cp      'A'
        jr      z,.voice                ; "APRL": built in, the ports are on
        ld      a,(FMSLT)
        ld      hl,7FF6h
        call    RDSLT
        or      1                       ; an FM-PAC's ports stay off until bit 0 of 7FF6h is set
        ld      e,a
        ld      a,(FMSLT)
        ld      hl,7FF6h
        call    WRSLT
.voice: ld      hl,FMREG
.vl:    ld      e,(hl)                  ; register, value pairs to FFh
        inc     e
        ret     z
        dec     e
        inc     hl
        ld      a,(hl)
        inc     hl
        call    OPLLW
        jr      .vl
.next:  ld      a,(FMSLT)
        bit     7,a                     ; an expanded slot: try its four secondary slots
        jr      z,.np
        add     a,4                     ; the next secondary slot
        bit     4,a
        jr      z,.ss
.np:    inc     c
        bit     2,c                     ; four primary slots
        jr      z,.ps
        ret
FMSLT:  DB      0
FMSIG:  DB      "OPLL"
; the user voice [DP2 3.4]: modulator x 3, carrier x 1, both percussive (the
; sound dies away with the key on); modulator level 22.5 dB, feedback 2;
; attack 15 for both, decay 9 / 6, release 8 / 7, sustain level 45 dB
FMREG:  DB      00h, 03h,  01h, 01h,  02h, 1Eh,  03h, 02h
        DB      04h, 0F9h, 05h, 0F6h, 06h, 0F8h, 07h, 0F7h
        DB      0Eh, 00h                ; rhythm off
        DB      20h, 0, 21h, 0, 22h, 0  ; keys off
        DB      30h, 03h, 31h, 03h, 32h, 03h  ; channels 0-2: the user voice, volume 3 (-9 dB)
        DB      0FFh
        ENDIF

;------------------------------------------------------------------------------
; KJPROBE: does a Kanji ROM answer on ports D8h/D9h? Character 0 (the
; ideographic space) reads as 32 zero bytes from a ROM; an empty port answers
; FFh (the open bus).
;   Clobbers: AF, BC.
;------------------------------------------------------------------------------
KJPROBE:
        xor     a
        out     (KJLO),a
        out     (KJHI),a
        ld      b,32
        ld      c,0
.kp:    in      a,(KJHI)
        or      c
        ld      c,a
        djnz    .kp
        xor     a
        cp      c                       ; C = 0: a ROM
        ld      a,1
        jr      z,.yes
        xor     a
.yes:   ld      (KANJI),a
        ret

;------------------------------------------------------------------------------
; VDPINIT: SCREEN 7 by the registers, the palette, the sprite tables, a clear
; screen in the frame colour. The 50/60 Hz bit of R#9 is kept as the BIOS set it.
;------------------------------------------------------------------------------
VDPINIT:
        call    VDPMODE
        ; (2026.3 r3) An MSX2+ or turbo R has the V9958, whose R#25-R#27 the V9938 lacks: R#25 the YJK and YAE
        ; colour modes, the left-border mask, the two-page horizontal scroll and WAIT (CMD, VDS, YAE, YJK, WTE, MSK,
        ; SP2), R#26 and R#27 the horizontal scroll [Yamaha, V9958 MSX-VIDEO Technical Data Book (1988), the
        ; register table]. A loader or a program before this one can leave them set (a YJK picture, a scroll), and
        ; SCREEN 7 would then show wrong colours or shifted; all three to 0. ROMVER 2 or 3 (SYSINIT) tells the
        ; V9958: the MSX2+ standard requires it, and a V9938 is not written past R#23.
        ld      a,(MSXV)
        cp      2
        jr      c,.v38
        ld      c,25
.r58:   xor     a
        call    VREG
        inc     c
        ld      a,c
        cp      28
        jr      nz,.r58
.v38:
        ld      a,(PAL50)               ; R#9: 212 lines, 50 Hz bit from the BIOS
        add     a,a
        or      80h
        ld      c,9
        call    VREG
        ; palette: R#16 = 0, then 2 bytes per colour
        xor     a
        ld      c,16
        call    VREG
        ld      hl,PALDAT
        ld      bc,32 * 256 + VDPP      ; R#16 = 0 then 16 colours x 2 bytes through port 9Ah
        otir                            ; in one OTIR: the palette port auto-increments
        ei
        ; the whole of page 0 and the atlas page in the frame colour / transparent
        ld      a,C_FRAME
        ld      (FCOL),a
        ld      hl,0
        ld      de,0
        ld      bc,512
        ld      a,212
        call    FILLH
        xor     a
        ld      (FCOL),a                ; page 1 (y 256-467) transparent: the atlas and the
        ld      hl,0
        ld      de,256                  ; save-unders are drawn into a clean page
        ld      bc,512
        ld      a,212
        call    FILLH
        call    WAITCE
        IF AVGLV
        call    AVPUT                   ; the average-time code waits in VRAM for the end of DATLOAD
        ENDIF
        jp      SPRINIT

; register, value pairs (end FFh) [V9938 Technical Data Book, register table]
VREGS:  DB      0,  0Ah                 ; GRAPHIC 6 (M5=1, M4=0, M3=1)
        DB      1,  62h                 ; display on, frame interrupt on, 16 x 16 sprites
        DB      2,  1Fh                 ; pattern name table: page 0
        DB      5,  0F7h                ; sprite attribute table F800h + 200h = FA00h (R#5, R#11)
        DB      11, 01h
        DB      6,  1Eh                 ; sprite patterns at F000h
        DB      7,  C_FRAME             ; border colour
        DB      8,  28h                 ; colour 0 not transparent (TP), 64K DRAM (VR), sprites on
        DB      10, 0                   ; colour table high bits
        DB      14, 0
        DB      15, 0
        DB      23, 0                   ; no vertical scroll
        DB      0FFh

;------------------------------------------------------------------------------
; VDPMODE: the mode registers (VREGS) only, no variables: START calls it first
; (before STRLOAD), because GRAPHIC 6 interleaves the VRAM for the CPU, so the
; tables must be written in the mode they are read in. Interrupts off.
;   Clobbers: AF, C, HL.
;------------------------------------------------------------------------------
VDPMODE:
        di
        ld      hl,VREGS
.r:     ld      c,(hl)
        inc     hl
        ld      a,c
        cp      0FFh
        ret     z
        ld      a,(hl)
        inc     hl
        call    VREG
        jr      .r

;------------------------------------------------------------------------------
; ATLAS: the 12 pieces into VRAM page 1 (y 256): white K Q R B N P at x 0-239,
; black at x 240-479, each coloured from its 2-bit shape (tools/pieces.py:
; 0 transparent, 1 outline, 2 fill, 3 inner line, mapped to each side's
; colours by PMAPW and PMAPB).
;   Clobbers: AF, BC, DE, HL, IX.
;------------------------------------------------------------------------------
ATLAS:  ld      c,0                     ; C = colour (0 white, 1 black)
.col:   ld      b,0                     ; B = shape 0-5
.shp:   push    bc
        ld      hl,PMAPW
        ld      a,c
        or      a
        jr      z,.m
        ld      hl,PMAPB
.m:     ld      (ATMAP),hl
        ld      a,b                     ; 200 bytes a shape: 40 x 20 pixels at 2 bits
        ld      hl,PIECES
        ld      de,200
        or      a
        jr      z,.s2
.s1:    add     hl,de
        dec     a
        jr      nz,.s1
.s2:    ld      de,TB                   ; two pixels a byte for SCREEN 7: the 2-bit codes become
        ld      b,200                   ; 4-bit colours through the side's map (PMAPW, PMAPB)
.dec:   ld      a,(hl)
        inc     hl
        push    bc
        push    hl
        ld      c,a
        rlca
        rlca
        call    .map                    ; pixel 0 (bits 7-6)
        add     a,a
        add     a,a
        add     a,a
        add     a,a
        ld      b,a
        ld      a,c
        rrca
        rrca
        rrca
        rrca
        call    .map                    ; pixel 1 (bits 5-4)
        or      b
        ld      (de),a
        inc     de
        ld      a,c
        rrca
        rrca
        call    .map                    ; pixel 2
        add     a,a
        add     a,a
        add     a,a
        add     a,a
        ld      b,a
        ld      a,c
        call    .map                    ; pixel 3
        or      b
        ld      (de),a
        inc     de
        pop     hl
        pop     bc
        djnz    .dec
        pop     bc
        push    bc
        ld      a,c                     ; x = colour x 240 + shape x 40
        ld      hl,0
        or      a
        jr      z,.x1
        ld      hl,240
.x1:    ld      a,b
        ld      de,40
        or      a
        jr      z,.x3
.x2:    add     hl,de
        dec     a
        jr      nz,.x2
.x3:    ld      de,L_ATLAS_Y
        ld      bc,40
        ld      a,20
        ld      ix,TB
        call    HMMCR                   ; each piece goes to VRAM page 1 once; the board copies
        pop     bc                      ; it from there with LMMM for the rest of the program
        inc     b
        ld      a,b
        cp      6
        jr      nz,.shp
        inc     c
        ld      a,c
        cp      2
        jp      nz,.col
        jp      WAITCE
.map:   and     3                       ; A = colour of the 2-bit code in A
        push    hl
        ld      hl,(ATMAP)
        add     a,l
        ld      l,a
        jr      nc,.m1
        inc     h
.m1:    ld      a,(hl)
        pop     hl
        ret
ATMAP:  DW      0

;------------------------------------------------------------------------------
; THSTRIP: render the cells of TH_CHARS once, in the status line's colours,
; each glyph centred in its 12-pixel cell, to VRAM page 1 (0, TH_Y).
;   Clobbers: AF, BC, DE, HL, IX.
;------------------------------------------------------------------------------
THSTRIP:
        ld      hl,TH_N * TH_CW         ; all 19 cells in one box: one HMMC at the end
        ld      a,16
        ld      d,C_WHITE
        ld      e,C_DARK
        call    TBOX
        ld      hl,TH_CHARS
        ld      bc,0                    ; BC = the cell's x
.c:     push    hl
        push    bc
        ld      a,(hl)
        ld      (STRB),a
        xor     a
        ld      (STRB+1),a
        ld      hl,STRB
        call    TWIDTH                  ; DE = the drawn width (with the glyph gap)
        ld      a,TH_CW
        sub     e
        srl     a                       ; centre
        pop     bc
        push    bc
        add     a,c
        ld      l,a
        ld      h,b
        call    TSETX
        ld      hl,STRB
        call    TSTR
        pop     bc
        ld      hl,TH_CW
        add     hl,bc
        ld      b,h
        ld      c,l
        pop     hl
        inc     hl
        ld      a,l
        cp      LOW (TH_CHARS + TH_N)
        jr      nz,.c
        ld      bc,0
        ld      de,TH_Y
        jp      TSHOW


