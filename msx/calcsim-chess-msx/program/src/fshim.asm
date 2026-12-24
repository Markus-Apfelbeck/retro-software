;==============================================================================
; CHESS MSX2 edition: the file shim of the cartridge and the CHESS.BIN builds
; (release 2026.2, 12 Dec 2026)
;
; The program reads its seven data files at start through four BDOS functions
; on one FCB, one file at a time: 0Fh open, 1Ah set the transfer address, 27h
; random block read (record size 1, so counts are bytes) and 10h close
; (STRLOAD, ENGLOAD, DATLOAD). The disk edition sends them to Disk BASIC's
; entry at F37Dh. The two other editions keep those loaders exactly as they
; are and change only where their BDOS calls go: in these builds the program's
; symbol BDOS is FSHIM (defs.asm), which answers the four functions for the
; program's own files from where the edition keeps them and hands every other
; call (a saved game, the PGN, the score file) to the real entry DOSENT.
;
;   - -DCART (the ROM cartridge): the files are in the cartridge's banks. The
;     shim maps the cartridge into page 1 and calls its file code there
;     (cart.asm: R_OPEN, R_READ), which knows the directory. Without a disk
;     ROM there is no BDOS at all (C-BIOS, an MSX2 without a drive): the other
;     calls are refused with DKHIT = 2, which disk.asm DKKINDA reports as
;     DK_NODRV, "No disk drive" in the status line (2026.3 cartridge r2;
;     2026.3 noted DKHIT 1, error 02h, and said "No disk"). Nothing is called
;     at F37Dh then, which holds no entry (C9h on C-BIOS 0.29a, 00h on the
;     NMS 8245's BIOS without its disk ROM, measured during the slot scan).
;   - -DBINARC (CHESS.BIN): the files follow the program inside CHESS.BIN
;     itself, after the part BLOAD reads. An open of a member opens CHESS.BIN
;     instead, and each read is moved by the member's offset and kept within
;     its length; the loaders see positions from 0 as before.
;
; Where it runs: page 3 at FSHIM (D880h), the bottom of the UI's stack area
; D880h-DCFFh; SYSINIT copies it there from the init-only part of the image,
; which the loads overwrite. Page 2 had 64 bytes left, too few for either half.
; The room above the stack (DD00h up to Disk BASIC's HIMEM) was tried first and
; is not free: the BDOS writes there during a call (CHESS.BIN on the NMS 8245,
; 12 Dec 2026: DD00h-DD01h overwritten during the engine file's reads). The
; stack needs far less than its 1,152 bytes: painted with E5h at the title, a
; game with a computer move, a save, a load, a new game and the help page
; reached down to DC6Eh, 146 bytes (the project's headless MSX driver); the engine
; searches on its own stack in page 1. The shim takes at most 140h bytes, so
; 832 remain, more than five times the depth measured. When BDOS is called, pages 0 and 1 hold the
; main ROM and BASIC (STRLOAD and ENGLOAD run before TAKEOVR, DSKCALL puts
; them back for its call), so the cartridge half puts BASIC back into page 1
; afterwards rather than reading the slot registers first.
;==============================================================================

DOSENT  EQU 0F37Dh              ; Disk BASIC's own entry (BDOS is this shim in these builds)
HPHYD   EQU 0FFA7h              ; H.PHYD: a disk ROM hooks it; RET (C9h) on a machine without one

; ARCENT: one member of CHESS.BIN in ARCDIR: the FCB name, the offset (24 bits), the length
        MACRO   ARCENT name, off, len
        DB      name
        DB      (off) & 0FFh, ((off) >> 8) & 0FFh, ((off) >> 16) & 0FFh
        DW      len
        ENDM

        IFDEF   CART
;------------------------------------------------------------------------------
; FSHIM (cartridge): C = the BDOS function, DE = FCB or address, HL = count.
; An open asks the cartridge first (CY back: not one of its files). A read
; or close goes to the cartridge while one of its files is open (FSON).
;
; A loader's start (2026.3 r4, 17 Dec 2026, calcsim #4361; LDRFLG, cart.asm).
; SofaROM 3.2's "Memory mapper" device, also its choice for "turboR mapper" on
; a 256 KB turbo R, keeps the cartridge in the machine's own mapper and reads
; its banks from the disk while the program runs. Measured in openMSX 20.0
; used as a black box (FS-A1ST and FS-A1GT, SofaROM under Nextor 2.1, every
; OUT to FCh-FEh traced):
;   - its bank cache is in segments 4 and up (banks 0-3 in segments 4 and 5),
;     and MSX-DOS 2 has no free segment left (EXTBIO D = 4, E = 2 answers
;     C = 0, with every SofaROM device), so the engine's size probe, its
;     choice without a list from ALL_SEG, takes the cache's segments;
;   - after a disk call another segment is in page 1 than the cartridge's
;     bank 0 (the language file's read ran into the TPA's page-1 segment);
;   - the extended BIOS's call leaves MSX-DOS 2's recorded segments in pages
;     0 and 2 on its way out (OUT FEh = 01h), and the program's page 2 held
;     the loader's own data when the call returned.
; So a loader's start reads every file it will need while the loader still
; works, and only then takes the memory:
;   - the language file is read as before (STRLOAD, into VRAM); bank 0 is
;     selected before each call of the cartridge's file code (below: SofaROM
;     patches the store into a call of its own, which maps the cartridge's
;     bank 0 again; on a cartridge it is the bank already there);
;   - the engine's open (ENGLOAD) first runs STAGEP, before anything is
;     written to RAM: the engine, the bitbase and the book, 41 KB, go from the
;     cartridge into VRAM page 1 (the map below); the program moves from page
;     2's segment into the TPA's page-2 segment (1); LDRFLG = 2. (A first
;     version staged after ENGLOAD: the engine's copy to 0100h took the TPA's
;     page 0, and SofaROM's next disk read of a bank never ended.) RAMINP puts
;     the TPA's segments 3 and 2 into pages 0 and 1 with the RAM; SEGPRE
;     calls no EXTBIO, and the engine probes segments 4 and up as on a
;     machine without MSX-DOS 2;
;   - from then on the shim reads those three files from VRAM (FSVR) and
;     answers every other call as on a machine without a disk ROM (DKHIT 2,
;     "No disk drive"): the loader's memory is gone, and with it the disk
;     system's segments may be. The TPA's segment numbers 0-3 (page 3 to page
;     0) are MSX-DOS 2's own; the engine's probe has always left 0-3 out.
; VRAM page 1 during a loader's start (y = 256 + (address - 10000h) / 256):
;   14000h-17EFFh CHESSENG.BIN (y 320-382; 2026.4: to 17BFFh), 18000h-1AFFFh KPKA (y 384-431),
;   1B000h-1DFFFh KPKD (y 432-479), 1E000h-1E5E9h BOOK (y 480-485): all of
;   page 1 from y 320, above the thinking strip (y 304-319). The menus'
;   save-under (y 320-418) and the SAN table (1C000h, y 448-460) are first
;   written in the game, after DATLOAD has read the files (ENGLOAD reads the
;   engine before); VDPINIT has filled page 1 before. Each file starts on a
;   4 KB boundary, so no 4 KB read crosses a 16 KB bank of R#14. Each data
;   file's 16-bit sum is checked by DATLOAD as for a disk.
;------------------------------------------------------------------------------
FSHIMS:
        DISP    FSHIM
FSHIMR: ld      a,(LDRFLG)
        cp      2
        jp      z,FSVR                  ; a loader's start, its files in VRAM
        dec     a
        jr      nz,.go                  ; 0FFh (the BIOS's start) or 3 (STAGEP at work): the cartridge
        ld      a,c                     ; a loader's start: the engine's open stages the files first
        cp      0Fh
        jr      nz,.go
        push    de
        inc     de
        ld      hl,SDIR                 ; its first entry: CHESSENG.BIN
        ld      b,11
.s:     ld      a,(de)
        cp      (hl)
        jr      nz,.s1
        inc     de
        inc     hl
        djnz    .s
.s1:    pop     de
        jr      nz,.go
        push    de
        call    STAGEP                  ; LDRFLG 3 meanwhile, 2 after
        pop     de
        ld      c,0Fh
        jp      FSVR
.go:    ld      a,c
        cp      0Fh
        jr      z,.rom                  ; open: the cartridge's directory first
        cp      1Ah
        jr      nz,.rc
        ld      (FSDTA),de              ; the transfer address: kept for R_READ, and
        call    FDISK                   ; the disk's BDOS gets it too, if there is one
        ret     z
        jp      DOSENT
.rc:    cp      27h
        jr      z,.mine
        cp      10h
        jr      nz,.dos
.mine:  ld      a,(FSON)
        or      a
        jr      z,.dos
.rom:   push    bc                      ; the cartridge into page 1, interrupts off
        di
        ld      a,(CARTSL)
        ld      c,1
        call    SETSLT
        xor     a                       ; (r4) bank 0 at 4000h, stated (see above)
        ld      (CREG4),a
        pop     bc
        call    R_FS                    ; C, DE, HL as given: A, HL, CY back
        push    af
        push    bc
        ld      a,(ROMSLT)              ; BASIC into page 1 again
        ld      c,1
        call    SETSLT
        pop     bc
        pop     af
        ei
        ret     nc                      ; answered by the cartridge
.dos:   call    FDISK                   ; not the cartridge's: the disk's, if there is one
        jp      nz,DOSENT
FNODRV: ld      a,2                     ; no disk ROM, no BDOS: refused (DKHIT 2, DK_NODRV)
        ld      (DKHIT),a
        ld      hl,0
        ld      a,0FFh
        ret
; FDISK: NZ when the disk's BDOS may be called: a disk ROM (H.PHYD hooked) and not a loader's start (r4)
FDISK:  ld      a,(LDRFLG)
        inc     a
        jr      nz,.no                  ; a loader's start: no disk calls (see above)
        ld      a,(HPHYD)
        cp      0C9h
        ret
.no:    xor     a
        ret
FSDTA:  DW      0                       ; the transfer address (1Ah)
FSON:   DB      0                       ; 1 while a cartridge file is open (R_OPEN sets, R_CLOSE clears)

;------------------------------------------------------------------------------
; FSVR: the staged files after a loader's start (see above). C = 0Fh open
; (FCB+16 = the length, FCB+24 = the entry; A = 0, or 0FFh: not staged), 1Ah
; the transfer address, 27h a block read (HL bytes from FCB+33, HL = read,
; A = 0 all, 1 fewer), 10h close; others refused as without a disk ROM.
;------------------------------------------------------------------------------
FSVR:   ld      a,c
        cp      1Ah
        jr      nz,.o
        ld      (FSDTA),de
        xor     a
        ret
.o:     cp      10h
        jr      nz,.op
        xor     a
        ret
.op:    cp      0Fh
        jr      nz,.rd
        push    de
        pop     ix
        ld      hl,SDIR
        ld      b,SDIRN
.e:     push    bc
        push    hl
        push    de
        inc     de                      ; the FCB's name against the entry's
        ld      b,11
.c:     ld      a,(de)
        cp      (hl)
        jr      nz,.n
        inc     de
        inc     hl
        djnz    .c
.n:     pop     de
        pop     hl
        pop     bc
        jr      z,.hit
        ld      a,l
        add     a,SDIRSZ
        ld      l,a
        jr      nc,.e1
        inc     h
.e1:    djnz    .e
        ld      a,0FFh                  ; not staged
        ret
.hit:   ld      (ix+24),l               ; the entry's address
        ld      (ix+25),h
        ld      bc,13
        add     hl,bc
        ld      a,(hl)                  ; the length staged (0: the copy failed)
        ld      (ix+16),a
        inc     hl
        ld      a,(hl)
        ld      (ix+17),a
        xor     a
        ld      (ix+18),a
        ld      (ix+19),a
        ret
.rd:    cp      27h
        jr      nz,FNODRV
        push    de
        pop     ix
        push    hl                      ; [asked]
        ld      e,(ix+33)               ; DE = the position
        ld      d,(ix+34)
        ld      l,(ix+16)
        ld      h,(ix+17)
        or      a
        sbc     hl,de                   ; HL = the bytes left
        jr      nc,.l
        ld      hl,0
.l:     pop     bc                      ; BC = asked
        push    hl
        or      a
        sbc     hl,bc
        pop     hl
        jr      c,.f                    ; fewer left than asked
        ld      h,b
        ld      l,c
.f:     push    bc                      ; [asked]
        push    hl                      ; [n]
        push    de                      ; [position]
        ld      l,(ix+24)               ; the VRAM address: the entry's base (11, 12) + the position
        ld      h,(ix+25)
        ld      bc,11
        add     hl,bc
        ld      a,(hl)
        inc     hl
        ld      h,(hl)
        ld      l,a                     ; HL = the base / 16 (16-byte units from 10000h)
        call    SVADR                   ; AHL = the VRAM address of the position (DE)
        call    SVSET                   ; read set-up
        pop     de
        pop     bc                      ; BC = n
        push    bc
        ld      hl,(FSDTA)
        call    SVIN
        pop     hl                      ; n
        ex      de,hl
        add     hl,de                   ; the position moves by n
        ld      (ix+33),l
        ld      (ix+34),h
        ex      de,hl
        pop     bc                      ; asked
        push    hl
        or      a
        sbc     hl,bc
        pop     hl
        ld      a,0
        jr      z,.r
        inc     a
.r:     or      a                       ; NC
        ei
        ret

; SVADR: HL = the base / 16 (from 10000h), DE = the offset: AHL = the 17-bit VRAM address
SVADR:  add     hl,hl                   ; *16
        add     hl,hl
        add     hl,hl
        add     hl,hl                   ; (below 10000h: the staged files lie in 14000h-1A5E9h)
        add     hl,de
        ld      a,1                     ; bit 16
        ret
; SVSET: VRAM address AHL for reading (B = 0) or writing (B = 40h): R#14 = A16-A14, then A7-A0, A13-A8.
;   Interrupts off from here (the interrupt reads S#0 through the same port).
SVSET:  di
        push    bc
        ld      c,a
        ld      a,h
        rlca
        rlca
        and     3
        sla     c
        sla     c
        or      c                       ; A16-A14
        out     (VDPC),a
        ld      a,8Eh                   ; R#14
        out     (VDPC),a
        ld      a,l
        out     (VDPC),a
        pop     bc
        ld      a,h
        and     3Fh
        or      b
        out     (VDPC),a
        ret
; SVIN / SVOUT: BC bytes between VRAM (as set up) and HL
SVIN:   ld      a,b
        or      c
        ret     z
        in      a,(VDPD)
        ld      (hl),a
        inc     hl
        dec     bc
        jr      SVIN
SVOUT:  ld      a,b
        or      c
        ret     z
        ld      a,(hl)
        out     (VDPD),a
        inc     hl
        dec     bc
        jr      SVOUT

;------------------------------------------------------------------------------
; STAGEP: a loader's start, from SEGPRE (see above): the files of SDIR from the
; cartridge into VRAM, the program into the TPA's page-2 segment, LDRFLG = 2.
; A file that cannot be read whole keeps the length 0 there, so its open finds
; nothing and the engine plays without it, as with a missing file on a disk.
;   Clobbers: all registers.
;------------------------------------------------------------------------------
STAGEP: ld      a,3
        ld      (LDRFLG),a
        ld      hl,SDIR
.f:     push    hl
        ld      de,SFCB                 ; a clean FCB with the entry's name
        push    de
        ld      b,40
        xor     a
.z:     ld      (de),a
        inc     de
        djnz    .z
        pop     de
        inc     de
        ld      bc,11
        ldir
        ld      de,SFCB
        ld      c,0Fh
        call    FSHIMR                  ; the cartridge's open (LDRFLG = 3)
        or      a
        jr      nz,.nx
        ld      hl,ENGBUF               ; each 4 KB block through ENGLOAD's buffer
        ld      (FSDTA),hl
        ld      hl,1
        ld      (SFCB+14),hl
        ld      hl,0
        ld      (SVPOS),hl
.b:     ld      de,SFCB
        ld      hl,ENGCHK
        ld      c,27h
        call    FSHIMR                  ; HL = the bytes read
        ld      a,h
        or      l
        jr      z,.eof
        push    hl
        pop     bc                      ; BC = n
        pop     hl                      ; the entry
        push    hl
        push    bc
        ld      de,11
        add     hl,de
        ld      a,(hl)
        inc     hl
        ld      h,(hl)
        ld      l,a
        ld      de,(SVPOS)
        call    SVADR
        ld      b,40h
        call    SVSET                   ; write set-up (interrupts off)
        pop     bc
        push    bc
        ld      hl,ENGBUF
        call    SVOUT
        ei
        pop     bc
        ld      hl,(SVPOS)
        add     hl,bc
        ld      (SVPOS),hl
        ld      a,b
        cp      HIGH ENGCHK             ; a full block: there may be more
        jr      z,.b
.eof:   pop     hl                      ; the entry: its length if the whole file came
        push    hl
        ld      de,13
        add     hl,de
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        push    hl
        ld      hl,(SVPOS)
        or      a
        sbc     hl,de
        pop     hl
        jr      z,.ok
        xor     a                       ; short or long: nothing staged
        ld      (hl),a
        dec     hl
        ld      (hl),a
.ok:    ld      de,SFCB
        ld      c,10h
        call    FSHIMR
        jr      .nx2
.nx:    pop     hl                      ; not opened: length 0
        push    hl
        ld      de,13
        add     hl,de
        xor     a
        ld      (hl),a
        inc     hl
        ld      (hl),a
.nx2:   pop     hl
        ld      de,SDIRSZ
        add     hl,de
        ld      a,l
        cp      LOW SDIRE
        jp      nz,.f
        ; the program into the TPA's page-2 segment (1), through page 1 (the RAM slot, segment 1)
        di
        ld      a,(RAM1)
        ld      c,1
        call    SETSLT
        ld      a,1
        out     (0FDh),a
        ld      hl,8000h
        ld      de,4000h
        ld      bc,4000h
        ldir
        ld      a,1
        out     (0FEh),a                ; page 2: the copy, byte for byte the same program
        ld      a,2
        out     (0FDh),a
        ld      a,(ROMSLT)              ; BASIC into page 1 again
        ld      c,1
        call    SETSLT
        ld      a,2
        ld      (LDRFLG),a
        ei
        ret
SVPOS:  DW      0
SFCB    EQU     TB                      ; STAGEP's own FCB (the text line buffer: nothing is drawn meanwhile)
; the staged files: the FCB name, the VRAM base / 16 from 10000h, the length (set to 0 when not staged)
SDIR:   DB      "CHESSENGBIN"           ; (first: its open starts the staging)
        DW      4000h / 16
        DW      E_FILEEND - E_API_TAB
SDIRSZ  EQU $ - SDIR
        DB      "KPKA    BIN"
        DW      8000h / 16
        DW      KPKLENA
        DB      "KPKD    BIN"
        DW      0B000h / 16
        DW      KPKLEND
        DB      "BOOK    BIN"
        DW      0E000h / 16
        DW      BOOKLEN
; TABLES.BIN is not staged: of page 1, 6,678 bytes are free behind the book and it has 8,960. Its open is answered "no
; file", and the engine plays with its plain tables after a loader's start.
SDIRE:
SDIRN   EQU (SDIRE - SDIR) / SDIRSZ
        ASSERT  E_FILEEND - E_API_TAB <= 4000h && KPKLENA <= 3000h && KPKLEND <= 3000h && BOOKLEN <= 2000h, "the staged files overlap (VRAM map above)"

;------------------------------------------------------------------------------
; RAMINP: RAMIN (sys.asm) for this build: the RAM slots into pages 0 and 1,
; and after a loader's start the TPA's segments with them: 3 in page 0 (where
; ENGLOAD puts the engine), and from STAGEP on 2 in page 1 (else the segments
; as found, as before r4).
;------------------------------------------------------------------------------
RAMINP: push    bc
        ld      a,(RAM0)                ; RAMAD0/RAMAD1, as the disk ROM found them at boot
        ld      c,0
        call    SETSLT
        ld      a,(RAM1)
        ld      c,1
        call    SETSLT
        ld      a,(LDRFLG)
        cp      0FFh
        jr      z,.x
        ld      c,a
        ld      a,3
        out     (0FCh),a
        dec     c
        jr      z,.x
        ld      a,2
        out     (0FDh),a
.x:     pop     bc
        ret
FSHIME:
        ENT
        ASSERT  FSHIME <= LDRFLG, "the file shim reaches LDRFLG"
        ENDIF

        IFDEF   BINARC
;------------------------------------------------------------------------------
; FSHIM (CHESS.BIN): C = the BDOS function, DE = FCB or address, HL = count.
; ARCDIR (below) lists the members: the 11-byte FCB name, the offset in
; CHESS.BIN (24 bits) and the length (16 bits), all fixed when the program
; is assembled (main.asm), since the members are packed after it in a fixed
; order; tools/mkbin.py writes the file from the same symbols and checks them.
;------------------------------------------------------------------------------
FSHIMS:
        DISP    FSHIM
FSHIMR: ld      a,c
        cp      0Fh
        jr      z,.open
        cp      27h
        jr      z,.read
        cp      10h
        jp      nz,DOSENT
        xor     a                       ; close: the member is done
        ld      (FSON),a
        jp      DOSENT

.open:  push    de                      ; a member's name?
        ld      hl,ARCDIR
        ld      b,ARCN
.d:     push    bc
        push    hl
        push    de
        inc     de                      ; FCB+1: the name
        ld      b,11
.c:     ld      a,(de)
        cp      (hl)
        jr      nz,.nx
        inc     de
        inc     hl
        djnz    .c
.nx:    pop     de
        pop     hl
        pop     bc
        jr      z,.hit
        push    bc                      ; the next entry (16 bytes)
        ld      bc,16
        add     hl,bc
        pop     bc
        djnz    .d
        pop     de
        jp      DOSENT                  ; not a member: the file itself
.hit:   ld      de,FSBASE               ; the member's offset and length into the shim
        ld      bc,11
        add     hl,bc
        ld      bc,5
        ldir
        pop     de
        push    de
        ld      hl,ARCNAM               ; the FCB now names CHESS.BIN
        inc     de
        ld      bc,11
        ldir
        pop     de
        ld      c,0Fh
        call    DOSENT
        or      a
        ret     nz                      ; CHESS.BIN not on the default drive
        inc     a
        ld      (FSON),a
        xor     a
        ret

.read:  ld      a,(FSON)
        or      a
        jp      z,DOSENT
        push    de                      ; IX = FCB (the shim's own use of IX is saved)
        ex      (sp),ix
        push    hl                      ; the count asked for
        ld      l,(ix+33)               ; the loader's position P (below 64 KB: 35, 36 stay 0)
        ld      h,(ix+34)
        ex      de,hl                   ; DE = P
        ld      hl,(FSLEN)
        or      a
        sbc     hl,de                   ; HL = the bytes left in the member
        jr      nc,.l
        ld      hl,0
.l:     pop     bc                      ; BC = the count asked for
        push    hl
        or      a
        sbc     hl,bc                   ; (CY = 0) left < asked: read only what is left
        pop     hl
        jr      c,.n
        ld      h,b
        ld      l,c
.n:     push    hl                      ; HL = the count to read
        ld      hl,(FSBASE)             ; the position in CHESS.BIN = offset + P
        add     hl,de
        ld      (ix+33),l
        ld      (ix+34),h
        ld      a,(FSBASE+2)
        adc     a,0
        ld      (ix+35),a
        pop     hl
        push    ix                      ; the FCB again after the call: the disk ROM's BDOS keeps
        push    ix                      ; no IX (measured: a CHESS.BIN read with IX trusted wrote the
        pop     de                      ; position through a stray pointer and read 4 KB of 15 KB)
        ld      c,27h
        call    DOSENT                  ; HL = the bytes read, A = 0 or 1 (fewer)
        pop     ix
        push    af
        push    hl
        ld      l,(ix+33)               ; the position back to the member's own count
        ld      h,(ix+34)
        ld      bc,(FSBASE)
        or      a
        sbc     hl,bc
        ld      (ix+33),l
        ld      (ix+34),h
        ld      (ix+35),0
        pop     hl
        pop     af
        pop     ix
        ret

ARCNAM: DB      "CHESS   BIN"
FSBASE: DS      3                       ; the open member's offset in CHESS.BIN
FSLEN:  DW      0                       ; ... and its length
FSON:   DB      0                       ; 1 while a member is open
ARCDIR:
        ARCENT  "CHESSSTRBIN", A_STR, STRSRCE - STRSRC
        ARCENT  "CHESSSTKBIN", A_STK, STKSRCE - STKSRC
        ARCENT  "CHESSENGBIN", A_ENG, E_FILEEND - E_API_TAB
        ARCENT  "KPKA    BIN", A_KPKA, KPKLENA
        ARCENT  "KPKD    BIN", A_KPKD, KPKLEND
        ARCENT  "BOOK    BIN", A_BOOK, BOOKLEN
        IF XAVERIV
        ARCENT  "TABLES  BIN", A_TAB, TABLEN
        ENDIF
        IF XNET
        ARCENT  "NETENG  BIN", A_NENG, NENGLEN
        ARCENT  "NETA    BIN", A_NETA, NETALEN
        ARCENT  "NETB    BIN", A_NETB, NETBLEN
        ARCENT  "NETR    BIN", A_NETR, NETRLEN
        ENDIF
ARCDIRE:
ARCN    EQU (ARCDIRE - ARCDIR) / 16
FSHIME:
        ENT
        ENDIF

        IFDEF   FSHIMON
        ASSERT  FSHIME <= FSHIM + 2C0h, "the file shim takes more of the stack's room than measured for"
        ENDIF
