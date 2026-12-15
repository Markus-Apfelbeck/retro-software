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
;------------------------------------------------------------------------------
FSHIMS:
        DISP    FSHIM
FSHIMR: ld      a,c
        cp      0Fh
        jr      z,.rom                  ; open: the cartridge's directory first
        cp      1Ah
        jr      nz,.rc
        ld      (FSDTA),de              ; the transfer address: kept for R_READ, and
        ld      a,(HPHYD)               ; the disk's BDOS gets it too, if there is one
        cp      0C9h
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
.dos:   ld      a,(HPHYD)               ; not the cartridge's: the disk's, if there is one
        cp      0C9h
        jp      nz,DOSENT
        ld      a,2                     ; no disk ROM, no BDOS: refused (DKHIT 2, DK_NODRV)
        ld      (DKHIT),a
        ld      hl,0
        ld      a,0FFh
        ret
FSDTA:  DW      0                       ; the transfer address (1Ah)
FSON:   DB      0                       ; 1 while a cartridge file is open (R_OPEN sets, R_CLOSE clears)
FSHIME:
        ENT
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
ARCDIRE:
ARCN    EQU (ARCDIRE - ARCDIR) / 16
FSHIME:
        ENT
        ENDIF

        IFDEF   FSHIMON
        ASSERT  FSHIME <= FSHIM + 140h, "the file shim takes more of the stack's room than measured for"
        ENDIF
