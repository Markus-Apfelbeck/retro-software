;==============================================================================
; CHESS MSX2 edition: the ROM cartridge (release 2026.2, 12 Dec 2026; revision 3, 17 Dec 2026)
;
; A 128 KB MegaROM on the ASCII 8 KB mapper. Bank 0 is this code; the banks
; after it hold the program's image and its seven data files, each from the
; start of a bank, in the order of CDIR below (tools/mkrom.py writes the image
; from the symbols of this assembly and checks every length against them).
;
; Why ASCII8 [MSX Datapack vol. 1, ASCII 1991, the MegaROM mappers; the
; register map below is the one every ASCII8 cartridge decodes]:
;   window 4000h-5FFFh  bank register 6000h-67FFh
;   window 6000h-7FFFh  bank register 6800h-6FFFh
;   window 8000h-9FFFh  bank register 7000h-77FFh
;   window A000h-BFFFh  bank register 7800h-7FFFh
; The program runs from RAM in pages 2 and 3 (it is a BLOAD image at 8000h)
; and the engine from RAM in pages 0 and 1, so only page 1 can show the
; cartridge, and only while a file is read. Within that one page the code must
; stay in place while the data moves under it. 8 KB banks give exactly that:
; this code in 4000h-5FFFh (bank 0, never switched), the data in 6000h-7FFFh
; through the register at 6800h, and both bank registers inside page 1. A
; 16 KB mapper (ASCII16) switches the whole page, the code with it, and would
; need a copier in RAM; the Konami mapper also fixes bank 0 at 4000h but puts
; its other registers at 8000h and A000h, outside the one page the cartridge
; may occupy here. ASCII8 is also the kind that loaders and flash cartridges
; recognise from the code itself: it alone writes to 6800h.
;
; Start [MSX2 Technical Handbook, ASCII 1987, ch. 5, the ROM header and the
; start-up sequence]: the BIOS finds "AB" at 4000h and calls CINIT with the
; cartridge in page 1, while it still scans the slots: a disk ROM in a later
; slot is not yet initialised. CINIT therefore only points the hook H.READ at
; CREADY. BASIC calls H.READ each time it is ready for a command ("Ok"), so
; the first call comes when the BIOS, the disk ROM and BASIC are all set up:
; the moment at which the disk edition's AUTOEXEC.BAS types its BLOAD. CREADY
; (an inter-slot call, RST 30h, with this cartridge in page 1) copies the
; program to 8000h, where BLOAD puts it, and starts it; from then on the
; program is the disk edition's, except that its file calls reach R_FS
; through the file shim (fshim.asm). The cartridge needs no disk drive; with
; one, saving games and the PGN work as on the disk. A disk that starts
; something of its own (MSX-DOS, an AUTOEXEC.BAS) keeps its turn, as it would
; without the cartridge.
;
; H.STKE, the hook usually named for this, was tried first and dropped (12 Dec
; 2026, NMS 8245 on the exhibit's core): with a disk ROM it is called from
; inside that ROM's boot, with the stack in the boot sector's buffer at
; C000h-C1FFh, and the disk system left in that state ran its interrupt hook
; so long that drawing the title took over 1,500 frames instead of ~460.
; (17 Dec 2026, measured on the same core, NMS 8245, FS-A1WSX, FS-A1ST: the
; disk ROM's boot looks at H.STKE, and a hooked H.STKE takes the place of
; AUTOEXEC.BAS: a disk whose AUTOEXEC.BAS never ends still let the cartridge
; start. So a cartridge that hooks H.STKE takes the turn of a disk that starts
; something of its own; the start stays at H.READ.)
;
; Started by a loader (2026.3 r3, 17 Dec 2026, calcsim #4359). The cartridge
; was loaded by SofaROM 3.2 (SofaRun) on a turbo R FS-A1ST and a Sanyo FD-70
; and did not start: a held screen. Reproduced with SofaROM 3.2 under Nextor
; 2.1 on an FS-A1ST, in openMSX 20.0 used as a black box with an instruction
; trace: SofaROM calls INIT through CALSLT with H.STKE's address (FEDAh)
; pushed as INIT's return. As the BIOS does, it runs H.STKE after the INITs,
; and a cartridge that is to run must either not return from INIT or hook
; H.STKE. CINIT returned with H.READ hooked; H.STKE held a RET, which took the
; loader's own data on the stack ("\NEXTOR.SYS") for an address, and the
; processor ran on in memory that held no program. BASIC never runs there, so
; H.READ never comes. The same start rebuilt on the project's core (a stub in
; RAM: the cartridge in page 1, LD HL,0FEDAh, PUSH HL, JP CALSLT to INIT, the
; loader's data above it) holds 2026.3 r2 the same way on the NMS 8245,
; FS-A1WSX and FS-A1ST.
; CINIT therefore looks for H.STKE's address among the 16 words above its own
; return address (CLOADR below): there it is a loader's start, and CINIT starts
; the program at once instead of returning. The BIOS's calls of INIT never
; have it there: measured on the NMS 8245, FS-A1WSX and FS-A1ST (Z80 and
; R800), each with no disk, a disk whose AUTOEXEC.BAS never ends, a Nextor
; IDE, a second 1 MB mapper and an expanded slot with the cartridge, the IDE
; and a 1 MB mapper in its sub-slots, and on C-BIOS: the slot scan's call
; (SP about F08Eh) and the disk ROM's second call (SP about C1E0h, in its boot
; sector's buffer) hold BIOS and disk-ROM return addresses, slot numbers and
; page addresses, never FEDAh. So the BIOS's start is the same as before.
;==============================================================================

CWIN    EQU 6000h               ; the data window (6000h-7FFFh)
CREG4   EQU 6000h               ; the bank register of 4000h-5FFFh (bank 0: this code)
CREG6   EQU 6800h               ; the bank register of the data window
CBANK   EQU 2000h               ; 8 KB
CNBANKS EQU 16 * (1 + XNET)     ; 128 KB, the next power of two above what the files need

; the image: the program, then the files, each from a bank's start
L_PROG  EQU PEND - PSTART
L_STR   EQU STRSRCE - STRSRC
L_STK   EQU STKSRCE - STKSRC
L_ENG   EQU E_FILEEND - E_API_TAB
B_PROG  EQU 1
B_STR   EQU B_PROG + (L_PROG + CBANK - 1) / CBANK
B_STK   EQU B_STR + (L_STR + CBANK - 1) / CBANK
B_ENG   EQU B_STK + (L_STK + CBANK - 1) / CBANK
B_KPKA  EQU B_ENG + (L_ENG + CBANK - 1) / CBANK
B_KPKD  EQU B_KPKA + (KPKLENA + CBANK - 1) / CBANK
B_BOOK  EQU B_KPKD + (KPKLEND + CBANK - 1) / CBANK
        IF XAVERIV
B_TAB   EQU B_BOOK + (BOOKLEN + CBANK - 1) / CBANK
        IF XNET
B_NENG  EQU B_TAB + (TABLEN + CBANK - 1) / CBANK
B_NETA  EQU B_NENG + (NENGLEN + CBANK - 1) / CBANK
B_NETB  EQU B_NETA + (NETALEN + CBANK - 1) / CBANK
B_NETR  EQU B_NETB + (NETBLEN + CBANK - 1) / CBANK
B_END   EQU B_NETR + (NETRLEN + CBANK - 1) / CBANK
        ELSE
B_END   EQU B_TAB + (TABLEN + CBANK - 1) / CBANK
        ENDIF
        ELSE
B_END   EQU B_BOOK + (BOOKLEN + CBANK - 1) / CBANK
        ENDIF
        ASSERT  B_END <= CNBANKS, "the files do not fit the cartridge"

        ORG     4000h
CHEAD:  DB      "AB"                    ; the ROM header
        DW      CINIT                   ; INIT
        DW      0, 0, 0                 ; no STATEMENT, DEVICE or TEXT
        DS      6, 0
        ; 4010h: the entry the file shim calls with the cartridge in page 1
        ASSERT  $ = 4010h
R_FS:   jp      RFS

;------------------------------------------------------------------------------
; CINIT: called by the BIOS during its slot scan, or by a loader, page 1 =
; this cartridge. With MSX-BASIC: H.READ := RST 30h, <this slot>, CREADY, RET
; (an inter-slot call to CREADY at BASIC's first "Ok"). Without it (C-BIOS),
; or from a loader (CLOADR): H.READ + 1 := <this slot> only, and CREADY at
; once; this call then never returns.
;------------------------------------------------------------------------------
CINIT:  xor     a                       ; both page-1 windows to their power-on banks, stated rather
        ld      (CREG4),a               ; than assumed; also the first stores a loader sees when it
        inc     a                       ; traces the header's INIT to tell the mapper (the exhibit's
        ld      (CREG6),a               ; detector traces 30 instructions: without these it saw none)
        ld      a,(ROMVER)
        or      a
        ret     z                       ; MSX1: not for this machine
        in      a,(PSLOT)               ; this slot: page 1's primary ...
        rrca
        rrca
        and     3
        ld      c,a
        ld      hl,EXPTBL
        add     a,l
        ld      l,a
        ld      a,(hl)
        and     80h
        jr      z,.p
        inc     hl                      ; ... and, if expanded, its secondary (SLTTBL + P)
        inc     hl
        inc     hl
        inc     hl
        ld      a,(hl)
        and     0Ch
        or      80h
.p:     or      c
        ld      (HREAD + 1),a           ; (SYSINIT reads this slot from here on every path)
        call    CBASIC
        jp      nz,CREADY               ; no BASIC, so no "Ok" will ever come: start now
        call    CLOADR
        jp      z,CLDRGO                ; a loader's start: nothing to return to, start now
        ld      hl,CREADY
        ld      (HREAD + 2),hl
        ld      a,0C9h
        ld      (HREAD + 4),a
        ld      a,0F7h                  ; RST 30h (CALLF), written last: the hook is whole when it is live
        ld      (HREAD),a
        ret

;------------------------------------------------------------------------------
; CLOADR: Z if H.STKE's address (FEDAh) is among the 16 words above CINIT's
; return address: a loader has pushed it as the return of its INIT call, the
; way SofaROM 3.2 does (see the header); NZ for the BIOS's calls. Called from
; CINIT with nothing of CINIT's own on the stack, so its own return address is
; word 0 here and CINIT's return word 1.
;   Clobbers: AF, B, HL.
;------------------------------------------------------------------------------
CLOADR: ld      hl,2
        add     hl,sp                   ; HL = CINIT's return address on the stack
        ld      b,16
.w:     ld      a,(hl)
        inc     hl
        cp      LOW HSTKE
        jr      nz,.n
        ld      a,(hl)
        cp      HIGH HSTKE
        ret     z
.n:     inc     hl
        djnz    .w
        or      1                       ; NZ: not found
        ret

;------------------------------------------------------------------------------
; CBASIC: Z if the main ROM holds MSX-BASIC, NZ if not.
;
; The criterion: the three bytes at 4666h of the main ROM's slot are CD 48 FF,
; CALL 0FF48h. 4666h is CHRGTR, the interpreter's "next character of the
; program text" routine, one of the BASIC entries the MSX standard fixes
; [MSX2 Technical Handbook, ASCII 1987, ch. 2, the BASIC interpreter's entry
; points: CHRGTR 4666H]; every cartridge that extends BASIC with a CALL
; statement or a device calls it there (CALBAS), so no MSX-BASIC can move it,
; and it begins with a call of its hook H.CHRG at FF48h [Red Book, Avalon
; Software 1985, the BASIC interpreter at 4666H and the hook list]. Measured
; on the project's dumps of the maker's ROMs: CD 48 FF at 4666h in the MSX1
; Toshiba HX-10 and HX-20, the MSX2 Philips NMS 8245 and Toshiba HX-34, the
; MSX2+ Panasonic FS-A1WSX and the turbo R FS-A1ST and FS-A1GT (MSX-BASIC
; 1.0 to 4.0). C-BIOS keeps page 1 of its main ROM empty: 00 00 00 at 4666h in
; its MSX1 and its European and Japanese MSX2 main ROMs (0.29a), whose first
; non-zero byte in page 1 is at 6678h. One byte would decide it today; three
; make the test independent of what a later C-BIOS may put into page 1.
;
; The main ROM's slot is slot 0 on every MSX, 0-0 if slot 0 is expanded: the
; ID is EXPTBL's bit 7 alone (as SYSINIT reads it). RDSLT leaves interrupts
; off; the BIOS calls INIT by CALSLT with them off already (measured: IFF1 = 0
; at CINIT on the NMS 8245's own BIOS and on C-BIOS), so that is no change.
;   Clobbers: AF, BC, DE, HL.
;------------------------------------------------------------------------------
CBASIC: ld      hl,4666h
        ld      de,.chrgtr
        ld      b,3
.c:     push    bc
        push    de
        push    hl
        ld      a,(EXPTBL)
        and     80h
        call    RDSLT
        pop     hl
        pop     de
        pop     bc
        ex      de,hl
        cp      (hl)
        ex      de,hl
        ret     nz                      ; not BASIC's CHRGTR
        inc     hl
        inc     de
        djnz    .c
        ret                             ; Z: MSX-BASIC
.chrgtr:
        DB      0CDh, 48h, 0FFh         ; CALL H.CHRG

;------------------------------------------------------------------------------
; CREADY: BASIC's first "Ok", or CINIT itself without BASIC or when a loader
; called it; page 1 = this cartridge, pages 2 and 3 = RAM (also during C-BIOS's
; slot scan, which calls INIT with its RAM in both pages). The hook back to RET
; (its slot byte stays: the program reads its slot from H.READ + 1, see
; init.asm SYSINIT), the program to 8000h, then its start. It never returns;
; nothing of the caller's frame is kept.
;------------------------------------------------------------------------------
CREADY: ld      a,0FFh                  ; the BIOS's or BASIC's start (LDRFLG, defs.asm)
        jr      CREADA
CLDRGO: ld      a,1                     ; a loader's start: LDRFLG 1 (2026.3 r4: the files staged in
                                        ; VRAM before the memory is taken; fshim.asm, STAGEP, RAMINP)
CREADA: ld      (LDRFLG),a
        di
        ld      sp,STACKT               ; the program's own stack (this call never returns)
        ld      a,0C9h
        ld      (HREAD),a
        xor     a                       ; the code window holds bank 0 (as at power-on)
        ld      (CREG4),a
        ld      a,B_PROG
        ld      hl,CWIN
        ld      de,PSTART
        ld      bc,L_PROG
        call    RCOPY
        IFDEF   CARTSTOP                ; test build: stay after the copy (the image can be read back)
        jr      $
        ENDIF
        jp      START

;------------------------------------------------------------------------------
; RFS: the file shim's call (fshim.asm), cartridge in page 1, interrupts off.
; C = 0Fh open, 27h random block read, 10h close; DE = the FCB, HL = count.
; Out: A as the BDOS would answer; HL = the bytes read (27h); CY: not one of
; the cartridge's files (open only; every other answer returns NC).
;------------------------------------------------------------------------------
RFS:    ld      a,c
        cp      0Fh
        jr      z,ROPEN
        cp      27h
        jr      z,RREAD
        xor     a                       ; close
        ld      (FSON),a
        ret

; ROPEN: the name at FCB+1 in CDIR? Then FCB+16 = its length (as the BDOS
; fills it), FCB+24 = its first bank (bytes the BDOS keeps for itself in an FCB
; it opens; this FCB never reaches the BDOS while it names a cartridge file)
ROPEN:  ld      hl,CDIR
        ld      b,CDIRN
.e:     push    bc
        push    de
        push    hl
        inc     de
        ld      b,11
.c:     ld      a,(de)
        cp      (hl)
        jr      nz,.n
        inc     de
        inc     hl
        djnz    .c
.n:     pop     hl
        pop     de
        pop     bc
        jr      z,.hit
        push    bc
        ld      bc,CDIRSZ
        add     hl,bc
        pop     bc
        djnz    .e
        scf                             ; not here
        ret
.hit:   push    de
        pop     ix
        ld      bc,11
        add     hl,bc
        ld      a,(hl)                  ; the first bank
        ld      (ix+24),a
        inc     hl
        ld      a,(hl)                  ; the length
        ld      (ix+16),a
        inc     hl
        ld      a,(hl)
        ld      (ix+17),a
        xor     a
        ld      (ix+18),a
        ld      (ix+19),a
        inc     a
        ld      (FSON),a
        xor     a                       ; A = 0: opened (NC)
        ret

; RREAD: up to HL bytes from the position FCB+33 (below 64 KB) to the transfer
; address; the position moves on. HL = the bytes read, A = 1 if fewer.
RREAD:  push    de
        pop     ix
        push    hl                      ; [asked]
        ld      e,(ix+33)               ; DE = the position P
        ld      d,(ix+34)
        ld      l,(ix+16)
        ld      h,(ix+17)
        or      a
        sbc     hl,de                   ; HL = the bytes left
        jr      nc,.l
        ld      hl,0                    ; (a position past the end reads nothing)
.l:     pop     bc                      ; BC = asked
        push    hl
        or      a
        sbc     hl,bc
        pop     hl
        jr      c,.n                    ; fewer left than asked: those
        ld      h,b
        ld      l,c
.n:     push    hl                      ; [n]
        push    bc                      ; [asked]
        ld      b,h
        ld      c,l                     ; BC = n
        ld      a,d                     ; the window address: 6000h + P mod 8 KB
        and     1Fh
        or      HIGH CWIN
        ld      h,a
        ld      l,e
        ld      a,d                     ; the bank: the file's first + P / 8 KB
        rlca
        rlca
        rlca
        and     7
        add     a,(ix+24)
        push    de
        ld      de,(FSDTA)
        call    RCOPY
        pop     de
        pop     bc                      ; asked
        pop     hl                      ; n
        ex      de,hl                   ; the position moves by n
        add     hl,de
        ld      (ix+33),l
        ld      (ix+34),h
        ex      de,hl                   ; HL = n
        or      a
        push    hl
        sbc     hl,bc
        pop     hl
        ld      a,0
        jr      z,.r                    ; all that was asked: A = 0
        inc     a                       ; fewer (the file's end): A = 1
.r:     or      a                       ; NC: answered (the compare's borrow must not reach the shim,
        ret                             ; which would take CY for "not a cartridge file")

;------------------------------------------------------------------------------
; RCOPY: BC bytes from bank A, window address HL (6000h-7FFFh), to DE. At
; 8000h the window steps to the next bank (the register is write-only, so the
; bank number rides in A'). Each bank's part goes by one LDIR (21 T a byte).
; IY is used as scratch (interrupts are off; the loaders keep nothing in IY).
;------------------------------------------------------------------------------
RCOPY:  ld      (CREG6),a
        ex      af,af'                  ; A' = the bank in the window
.b:     ld      a,b
        or      c
        ret     z
        push    hl
        xor     a                       ; HL = 8000h - HL: the room left in this bank
        sub     l
        ld      l,a
        ld      a,HIGH 8000h
        sbc     a,h
        ld      h,a
        or      a
        sbc     hl,bc                   ; room - count
        jr      nc,.all                 ; the rest fits in this bank
        push    hl
        pop     iy                      ; IY = room - count (minus what goes to the next bank)
        add     hl,bc
        ld      b,h
        ld      c,l                     ; BC = room
        pop     hl
        ldir                            ; to the window's end
        push    iy                      ; BC = count - room
        pop     hl
        xor     a
        sub     l
        ld      c,a
        ld      a,0
        sbc     a,h
        ld      b,a
        ex      af,af'                  ; the next bank, from the window's start
        inc     a
        ld      (CREG6),a
        ex      af,af'
        ld      hl,CWIN
        jr      .b
.all:   pop     hl
        ldir
        ret

; the directory: the FCB name, the first bank, the length
CDIR:   DB      "CHESSSTRBIN", B_STR
        DW      L_STR
CDIRSZ  EQU $ - CDIR
        DB      "CHESSSTKBIN", B_STK
        DW      L_STK
        DB      "CHESSENGBIN", B_ENG
        DW      L_ENG
        DB      "KPKA    BIN", B_KPKA
        DW      KPKLENA
        DB      "KPKD    BIN", B_KPKD
        DW      KPKLEND
        DB      "BOOK    BIN", B_BOOK
        DW      BOOKLEN
        IF XAVERIV
        DB      "TABLES  BIN", B_TAB
        DW      TABLEN
        ENDIF
        IF XNET
        DB      "NETENG  BIN", B_NENG
        DW      NENGLEN
        DB      "NETA    BIN", B_NETA
        DW      NETALEN
        DB      "NETB    BIN", B_NETB
        DW      NETBLEN
        DB      "NETR    BIN", B_NETR
        DW      NETRLEN
        ENDIF
CDIRN   EQU ($ - CDIR) / CDIRSZ
CEND:
        ASSERT  CEND <= CWIN, "the cartridge's code reaches its data window"
