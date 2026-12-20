;==============================================================================
; disk.asm - disk access during the game: the error-proof BDOS wrapper, the
; PGN export (save/load and the score file, save.asm, use the same wrapper)
;
; A disk error must never leave the program. Disk BASIC's own handler turns a
; physical error into a BASIC error ("Disk offline", "Write protected") and so
; ends the program. DSKCALL therefore takes over, for the length of one BDOS
; call, the disk ROM's two exits:[^1][^2]
;   - (F323h): a pointer to a cell that holds the error handler's address
;     (double indirection). The disk ROM calls it with A = the drive and C =
;     the error: bit 7 bad FAT, bit 0 1 = writing, bits 3-1 000 write
;     protected, 001 not ready (no disk), 010 CRC, 011 seek, 100 record not
;     found, 101 write fault, 110 other. It answers C = 0 ignore, 1 retry,
;     2 abort. DSKERR notes the error and answers abort.
;   - (F1E6h): where the disk ROM goes on "abort": DSKABT puts back the stack
;     pointer of the call and returns to DSKCALL's caller with A = 0FFh. Under
;     MSX-DOS 1 only: under MSX-DOS 2 the same bytes are the target of a jump in
;     the kernel's jump table at F1E5h (measured on the FS-A1ST, 12 Dec 2026:
;     F1E5h C3 D9 ECh), so DSKCALL leaves them alone there (DOS2, from SYSINIT).
;   - (F325h), the CTRL+C/CTRL+STOP exit, goes to DSKABT as well. It is a pointer to a
;     cell like F323h, and under MSX-DOS 2 the kernel also leaves through it when
;     DSKERR has answered "abort". Up to 2026.7 it held DSKABT itself: the kernel
;     took the routine's first two bytes, EDh 7Bh, for the address and jumped to
;     7BEDh in its own ROM. Whether the program came back from there depended on
;     what lay where that code went next (traced on the FS-A1ST, 20 Dec 2026;
;     calcsim #4657). DKABCL (build.sh) = 1 points it at the cell DKAP.
; The three cells are put back after every call. Pages 0 and 1 hold the main
; ROM and BASIC for the call (as at start), so the BIOS's interrupt runs and
; the disk ROM can time its motor; DSKREST keeps it so for ~3 s at the end.
;
; [^1]: Ramon van der Winkel, "Disk I/O error handling in MSX-DOS 1", trans.
;       Laurens Holst, MSX Assembly Page, 22 February 1992,
;       https://map.grauw.nl/articles/dos-error-handling.php.
; [^2]: Joost Klootwijk, "Description of the MSX-BDos 1 system area" (n.d.),
;       https://www.kameli.net/lt/bdos1var.txt (F323h error handler, F325h
;       CTRL+C handler, F1E6h abort address).
;==============================================================================

DKVERR  EQU 0F323h              ; -> a cell with the error handler's address
DKVCTC  EQU 0F325h              ; -> a cell with the CTRL+C handler's address; DOS 2's abort too
DKVABT  EQU 0F1E6h              ; abort address
DKBSZ   EQU TBS * 16            ; the disk buffer is the text line buffer: no text is
DKBUF   EQU TB                  ; drawn while a file is built, written or checked
PGNBSZ  EQU 512                 ; the PGN's write buffer (its first part)
PGNBUF  EQU DKBUF

; disk error kinds (DKKIND), for the status line
DK_OK    EQU 0
DK_WP    EQU 1                  ; write protected
DK_NONE  EQU 2                  ; not ready: no disk
DK_FULL  EQU 3                  ; the disk or its directory is full
DK_OTHER EQU 4
DK_NOF   EQU 5                  ; load: no saved game on the disk
DK_BAD   EQU 6                  ; load: the file is not a valid saved game
        IFDEF   CART
DK_NODRV EQU 7                  ; the cartridge on a machine without a disk ROM: no BDOS (fshim.asm)
        ENDIF

;------------------------------------------------------------------------------
; DSKCALL: BDOS function C with DE (and HL) through Disk BASIC's entry, ROMs in
; pages 0 and 1 for the call only. Out: A = the function's result, or 0FFh
; after a physical error (DKCODE = the disk ROM's error byte, DKHIT = 1).
;   Clobbers: all registers (outside code is called).
;------------------------------------------------------------------------------
        IFDEF   DKPAD                   ; test build: the disk code moved up by DKPAD bytes
        DS      DKPAD, 0
        ENDIF
DSKCALL:
        ld      (DKBC),bc
        ld      (DKDE),de
        ld      (DKHL),hl
        di
        call    ROMIN
        ld      hl,(DKVERR)
        ld      (DKO1),hl               ; the disk ROM's three exits saved ...
        ld      hl,(DKVCTC)
        ld      (DKO2),hl
        ld      hl,DKEP                 ; ... and pointed at this program for one BDOS call
        ld      (DKVERR),hl
        IF      DKABCL
        ld      hl,DKAP
        ELSE
        ld      hl,DSKABT               ; (up to 2026.7: wrong, see the head of this file)
        ENDIF
        ld      (DKVCTC),hl
        ld      a,(DOS2)                ; F1E6h is DOS 1's abort cell only: under DOS 2 it is the
        or      a                       ; address in a JP of the kernel's own jump table (F1E5h),
        jr      nz,.d2                  ; which this patch once sent to DSKABT (the DOS 2 hang)
        ld      hl,(DKVABT)
        ld      (DKO3),hl
        ld      hl,DSKABT
        ld      (DKVABT),hl
.d2:
        xor     a
        ld      (DKHIT),a
        ei
        ld      bc,(DKBC)
        ld      de,(DKDE)
        ld      hl,(DKHL)
        ld      (DKSP),sp               ; the stack to come back to if the disk ROM aborts
        call    BDOS
DKRET:  di
        ld      (DKHL),hl               ; the function's HL (records read)
        push    af
        ld      hl,(DKO1)
        ld      (DKVERR),hl
        ld      hl,(DKO2)
        ld      (DKVCTC),hl
        ld      a,(DOS2)
        or      a
        jr      nz,.r2
        ld      hl,(DKO3)
        ld      (DKVABT),hl
.r2:    pop     af
        IFDEF   DKSTEP                  ; debug: count the call, ~5 s pause (disk images between calls)
        push    af
        ld      a,(DKSTN)
        inc     a
        ld      (DKSTN),a
        ei
        ld      b,0
.ps:    halt
        djnz    .ps
        di
        pop     af
        ENDIF
        ret                             ; interrupts stay off: DSKDONE switches back
        IFDEF   DKSTEP
DKSTN:  DB      0
        ENDIF
; DSKABT: the disk ROM's abort (and CTRL+STOP) exit
;   Clobbers: AF, B, HL, SP.
DSKABT: ld      sp,(DKSP)               ; abort: back to DSKCALL's stack, the call failed
        ld      a,0FFh
        jr      DKRET
; DSKERR: the disk ROM's error handler (A = drive, C = error): note it, abort
;   Clobbers: A, C.
DSKERR: ld      a,c
        ld      (DKCODE),a
        ld      a,1
        ld      (DKHIT),a
        ld      c,2                     ; C = 2: abort, never retry and never the BASIC error
        ret
DKEP:   DW      DSKERR
        IF      DKABCL
DKAP:   DW      DSKABT
        ENDIF

; DSKON / DSKDONE: around a series of DSKCALLs. DSKDONE waits ~3 s with the
; BIOS's interrupt (the disk ROM stops the motor on its frame hook), then RAM
; into pages 0 and 1 and the program's interrupt again.
;   Clobbers: AF, B.
DSKDONE:
        call    ROMIN                   ; the ROMs and the BIOS's interrupt for about 3 s (150
        ei
        ld      b,150                   ; frames): the disk ROM stops the motor on its frame
.w:     halt                            ; hook; without it the drive would run on
        djnz    .w
        di
        call    RAMIN
        ei
        ret

; DKKINDA: A = the error kind (DK_*) from DKHIT/DKCODE (A = the BDOS result in)
;   Clobbers: AF, C.
DKKINDA:
        ld      c,a
        ld      a,(DKHIT)
        or      a
        jr      nz,.phys
        ld      a,c
        or      a
        ret     z                       ; DK_OK
        ld      a,DK_FULL               ; a logical failure of create/write: full
        ret
.phys:
        IFDEF   CART
        cp      2                       ; DKHIT 2: the file shim found no BDOS to ask
        ld      a,DK_NODRV
        ret     z
        ENDIF
        ld      a,(DKCODE)
        and     0Eh                     ; error bits 3-1: 000 write protected
        ld      a,DK_WP
        ret     z
        ld      a,(DKCODE)
        and     0Eh
        cp      02h                     ; 001 not ready: no disk
        ld      a,DK_NONE
        ret     z
        ld      a,DK_OTHER
        ret

;------------------------------------------------------------------------------
; File helpers on DSKCALL (FCB at FCB, one file at a time)
;------------------------------------------------------------------------------
; DKNAME: a clean FCB for the 11-byte name at HL (default drive)
;   Clobbers: F, BC, DE, HL.
DKNAME: push    hl
        ld      hl,FCB
        ld      b,40
.c:     ld      (hl),0
        inc     hl
        djnz    .c
        pop     hl
        ld      de,FCB+1
        ld      bc,11
        ldir
        ret
; DKRND: record size 1, random record 0, the DTA = DE
;   Clobbers: all registers (outside code is called).
DKRND:  ld      hl,1
        ld      (FCB+14),hl             ; record size 1: counts and positions are bytes
        dec     hl
        ld      (FCB+33),hl
        ld      (FCB+35),hl
        ld      c,1Ah
        jp      DSKCALL
; DKCREAT: create the file named at HL (an old one is emptied), the DTA = DE,
; BC = the bytes it will take at most. Out: A = DK_*, Z = created.
; The room is checked first (DKROOM): measured on the NMS 8245's disk ROM, a
; create on a full disk succeeds, the block write fails, and the delete of that
; empty file then freed a cluster that belonged to no file of it (FAT entry 249
; FFFh -> 0, in a scripted test on the exhibit): on a real disk a cluster of another
; file. So a full disk never reaches the create. (An old file of the same name
; is not counted as room: a full disk refuses to overwrite it too.)
;   Clobbers: all registers (outside code is called).
DKCREAT:
        push    hl
        push    de
        call    DKROOM
        pop     de
        pop     hl
        or      a
        ret     nz
        push    de
        call    DKNAME
        ld      de,FCB
        ld      c,16h                   ; 16h: create (an old file of the name is emptied)
        call    DSKCALL
        call    DKKINDA
        pop     de
        or      a
        ret     nz
        call    DKRND
        xor     a
        ret
; DKROOM: A = DK_OK when BC bytes fit the free clusters of the default
; drive, else DK_FULL (or the physical error's kind). BDOS 1Bh (allocation
; information, E = 0): A = sectors per cluster, HL = free clusters; 512-byte
; sectors (every MSX disk format).[^4] Free sectors = HL x A >= the sectors
; needed (BC + 511) / 512, which is the same as the clusters needed fitting.
;
; [^4]: ASCII Corporation, *MSX2 Technical Handbook* (Tokyo: ASCII, 1987),
;       ch. 3, MSX-DOS system call 1Bh (get allocation table information).
;   Clobbers: all registers (outside code is called).
DKROOM:
        IFDEF   NOROOM                  ; debug: the check off (the full-disk finding's bisection)
        xor     a
        ret
        ENDIF
        ld      hl,511                  ; sectors = (bytes + 511) / 512
        add     hl,bc
        ld      a,h                     ; the sectors needed (B = HL / 512)
        srl     a
        ld      (DKNEED),a
        ld      e,0
        ld      c,1Bh
        call    DSKCALL
        ld      b,a
        ld      a,(DKHIT)
        or      a
        jr      z,.r
        jp      DKKINDA
.r:     ld      hl,0                    ; HL = free clusters x sectors per cluster
        ld      de,(DKHL)
.m:     add     hl,de                   ; free sectors by addition: A sectors a cluster, small
        djnz    .m
        ld      a,(DKNEED)
        ld      e,a
        ld      d,0
        or      a
        sbc     hl,de
        ld      a,DK_OK
        ret     nc
        ld      a,DK_FULL
        ret
DKNEED: DB      0

; DKWRITE: HL bytes from the DTA at the random record (which moves on).
; Out: A = DK_* (a logical failure counts as a full disk)
;   Clobbers: all registers (outside code is called).
DKWRITE:
        ld      de,FCB
        ld      c,26h                   ; 26h: random block write, HL bytes at the DTA
        call    DSKCALL
        jp      DKKINDA
; DKFIN: close the written file; A = the first write failure (DK_*) in: then the
; half file is deleted (nothing half-written stays). Ends the series (DSKDONE).
; Out: A = DK_*
;   Clobbers: all registers (outside code is called).
DKFIN:  push    af
        ld      de,FCB
        ld      c,10h                   ; close
        call    DSKCALL
        call    DKKINDA
        ld      b,a
        pop     af
        or      a
        jr      nz,.del
        ld      a,b
        jr      DKEND
.del:   push    af                      ; the delete only after ~256 frames with the disk
        ei                              ; ROM's interrupt: measured (NMS 8245 and FS-A1ST
        ld      b,0                     ; disk ROMs, scripted test):
.dw:    halt                            ; a write that failed on a full disk leaves the
        djnz    .dw                     ; ROM's FAT buffer altered (entry F9h freed), and a
        di                              ; delete right after writes it out; after the pause
        ld      de,FCB                  ; the FAT on the disk stays as it was
        ld      c,13h                   ; delete
        call    DSKCALL
        pop     af
; DKEND: A = DK_* kept through DSKDONE
DKEND:  push    af
        call    DSKDONE
        pop     af
        ret

;------------------------------------------------------------------------------
; PGNSAVE: the game as CHESS.PGN on the disk in the default drive (PGN export
; format: the seven-tag roster, SAN with letters, lines under 80 characters).
; PGNWRT: the same to the file named at HL; A = 1 adds the score tags (the
; player's statistics: score file, save.asm SCSAVE). PGNPRE must have run
; before the first disk call (what lives in pages 0 and 1 is read there).
; Out: A = DK_* (the status line says it); the game goes on in every case.
;   Clobbers: all registers (outside code is called).
;------------------------------------------------------------------------------
PGNSAVE:
        call    PGNPRE
        ld      hl,PGNNAM
        xor     a
; PGNWRT: the game as PGN to the file named at HL (see above).
PGNWRT: ld      (PGNSC),a
        push    hl                      ; at most 640 + 10 bytes a ply (a ply's SAN
        ld      hl,(GPLY)               ; is at most 7 characters, a space, every
        add     hl,hl                   ; other one a move number)
        ld      d,h
        ld      e,l
        add     hl,hl
        add     hl,hl
        add     hl,de
        ld      bc,640
        add     hl,bc
        ld      b,h
        ld      c,l
        pop     hl
        ld      de,PGNBUF
        call    DKCREAT
        jr      nz,DKEND
        xor     a
        ld      (PGNERR),a
        ld      (PGNCOL),a
        ld      hl,PGNBUF
        ld      (PGNP),hl
        call    PGNTEXT
        call    PGNFL                   ; the rest
        ld      a,(PGNERR)
        jr      DKFIN
; PGNPRE: the side to move, copied while RAM is in
; pages 0 and 1 (the disk calls put the ROMs there)
;   Clobbers: A.
PGNPRE: ld      a,(E_STM)               ; the side to move is kept before the move, for the
        ld      (PGNSTM),a              ; game's result line
        ret
PGNNAM: DB      "CHESS   PGN"

; PGNFL: write the buffer (PGNBUF .. PGNP) with a random block write; the
; first failure is kept in PGNERR (later writes are skipped)
PGNFL:  ld      hl,(PGNP)               ; the PGN text is written in buffer-sized blocks: the
        ld      de,PGNBUF               ; whole game never has to fit in RAM at once
        or      a
        sbc     hl,de
        ret     z
        ld      (PGNP),de
        ld      a,(PGNERR)
        or      a                       ; after a write error nothing more is written; DKFIN
        ret     nz                      ; then deletes the half-written file
        call    DKWRITE
        ld      (PGNERR),a
        ret

; PGNCH: one character A to the file
;   Keeps: HL and BC. The buffer's write goes through BDOS, which changes BC, and
;   PGNTOK still needs B, the token's length, after the space in front of it.
;   Until 2026.3 B was lost whenever the 512-byte buffer filled on that space,
;   and the line after it ran past 79 characters (FS-A1ST, the score file of the
;   400-ply test game: 82; 2026.3).
;   Clobbers: the other registers when the buffer is written (outside code is called).
PGNCH:  push    hl
        push    bc
        ld      hl,(PGNP)
        ld      (hl),a
        inc     hl
        ld      (PGNP),hl
        ld      a,l
        sub     LOW (PGNBUF + PGNBSZ)
        ld      a,h
        sbc     a,HIGH (PGNBUF + PGNBSZ)
        call    nc,PGNFL
        pop     bc
        pop     hl
        ret
; PGNSTR: the string at HL (00h-terminated); PGNNL: CR LF
;   Clobbers: all registers (outside code is called).
PGNSTR: ld      a,(hl)
        or      a
        ret     z
        cp      94h                     ; the en dash (NAMEF): "-" in the Latin-1 file
        jr      nz,.c
        ld      a,'-'
.c:     call    PGNCH
        inc     hl
        jr      PGNSTR
; PGNNL: end a PGN line (CR LF) and start the column count again.
PGNNL:  ld      a,13
        call    PGNCH
        ld      a,10
        call    PGNCH
        xor     a
        ld      (PGNCOL),a
        ret
; PGNTOK: a movetext token at HL (B = its length): a line break first when the
; line would reach 80 characters, else a space between tokens
;   Clobbers: all registers (outside code is called).
PGNTOK: ld      a,(PGNCOL)
        or      a
        jr      z,.p
        add     a,b
        cp      79                      ; PGN's export format keeps lines below 80 characters
        jr      c,.sp                   ; (PGN standard, 8.2.1): a token that would pass column
        call    PGNNL                   ; 79 starts a new line
        jr      .p
.sp:    ld      a,' '
        call    PGNCH
        ld      a,(PGNCOL)
        inc     a
        ld      (PGNCOL),a
.p:     ld      a,(PGNCOL)
        add     a,b
        ld      (PGNCOL),a
        jr      PGNSTR

; PGNTEXT: the tags and the movetext
;   Clobbers: all registers (outside code is called).
PGNTEXT:
        ld      hl,PGNT1                ; Event, Site
        call    PGNSTR
        call    RTCDATE                 ; Date from the clock chip
        ld      hl,STRB
        call    PGNSTR
        ld      hl,PGNTE
        call    PGNSTR
        ld      hl,PGNT2                ; Round
        call    PGNSTR
        ld      hl,PGNTW
        call    PGNSTR
        ld      a,(COMPS)               ; White: the engine when it plays White
        or      a
        call    PGNWHO
        ld      hl,PGNTB
        call    PGNSTR
        ld      a,(COMPS)
        cp      8
        call    PGNWHO
        ld      hl,PGNTR
        call    PGNSTR
        call    PGNRES
        push    hl
        call    PGNSTR
        ld      hl,PGNTE
        call    PGNSTR
        ld      a,(PGNSC)               ; the score file: the statistics as tags
        or      a
        call    nz,SCTAGS
        call    PGNNL
        ld      hl,0                    ; the moves
.m:     ld      de,(GPLY)
        or      a
        push    hl
        sbc     hl,de
        pop     hl
        jr      nc,.r
        bit     0,l
        jr      nz,.san
        push    hl                      ; a move number before White's move
        srl     h
        rr      l
        inc     hl
        ld      de,STRB
        call    DEC16
        ld      a,'.'
        ld      (de),a
        inc     de
        xor     a
        ld      (de),a
        ld      hl,STRB
        call    STRLEN
        call    PGNTOK
        pop     hl
.san:   push    hl
        call    SANPTR                  ; HL = the ply's SAN (figurines 80h-85h;
                                        ; interrupts stay off between the disk calls)
        ld      de,STRB
        ld      b,0
.c:     ld      a,(hl)
        or      a
        jr      z,.c2
        cp      80h                     ; a figurine (80h-85h) becomes its English letter: PGN
        jr      c,.c1                   ; uses K Q R B N, whatever the screen's language
        push    hl
        sub     80h
        ld      l,a
        ld      h,0
        push    de
        ld      de,PGNPC
        add     hl,de
        pop     de
        ld      a,(hl)
        pop     hl
.c1:    ld      (de),a
        inc     de
        inc     hl
        inc     b
        jr      .c
.c2:    ld      (de),a
        ld      hl,STRB
        call    PGNTOK
        pop     hl
        inc     hl
        jr      .m
.r:     pop     hl                      ; the result as the last token
        call    STRLEN
        call    PGNTOK
        jp      PGNNL
PGNPC:  DB      "KQRBNP"
; PGNWHO: Z = the engine plays this side: its name; else the player's name
; when one was entered and the computer plays the other side, else "Player";
; then "]"
;   Clobbers: all registers (outside code is called).
PGNWHO: ld      hl,NAMEF                ; "CalcSim Chess MSX - 2026.7 Xaver III.1" (panel.asm)
        jr      z,.n
        ld      hl,PGNPL
        ld      a,(COMPS)
        inc     a
        jr      z,.n                    ; two players
        ld      a,(PNAME)
        or      a
        jr      z,.n
        ld      hl,PNAME
.n:     call    PGNSTR
        ld      hl,PGNTE
        jp      PGNSTR
; PGNRES: HL = the result ("1-0", "0-1", "1/2-1/2", "*")
;   Clobbers: AF, HL.
PGNRES: ld      a,(OVER)
        ld      hl,PGNR4
        or      a
        ret     z
        cp      S_MATE
        ld      hl,PGNR3
        ret     nz                      ; stalemate and the draws
        ld      a,(PGNSTM)              ; mate: the side to move lost
        or      a
        ld      hl,PGNR2
        ret     z
        ld      hl,PGNR1
        ret
; STRLEN: B = the length of the string at HL
;   Clobbers: AF, B.
STRLEN: push    hl
        ld      b,0
.l:     ld      a,(hl)
        or      a
        jr      z,.x
        inc     hl
        inc     b
        jr      .l
.x:     pop     hl
        ret
PGNT1:  DB      '[Event "Casual game"]', 13, 10, '[Site "MSX"]', 13, 10, '[Date "', 0
PGNT2:  DB      '[Round "-"]', 13, 10, 0
PGNTW:  DB      '[White "', 0
PGNTB:  DB      '[Black "', 0
PGNTR:  DB      '[Result "', 0
PGNTE:  DB      '"]', 13, 10, 0
PGNPL:  DB      "Player", 0
PGNR1:  DB      "1-0", 0
PGNR2:  DB      "0-1", 0
PGNR3:  DB      "1/2-1/2", 0
PGNR4:  DB      "*", 0

;------------------------------------------------------------------------------
; RTCDATE: STRB = the date "YYYY.MM.DD" from the clock chip (RP5C01, ports
; B4h register / B5h data, block 0: registers 7-8 day, 9-10 month, 11-12 year
; as BCD digits, the year counted from 1980 as MSX-BASIC and MSX-DOS read it);
; "????.??.??" (PGN's unknown date) when a digit or the month or day is out of
; range (a clock never set).[^3]
;
; [^3]: ASCII Corporation, *MSX2 Technical Handbook* (Tokyo: ASCII, 1987),
;       ch. 5, sect. 6 (the CLOCK-IC: blocks, the MODE register #13, "the year
;       ... adding the offset 80"), ch. 3 (MSX-DOS dates 1980-2079).
;   Clobbers: AF, BC, DE, HL, IX, AF'.
;------------------------------------------------------------------------------
RTCDATE:
        ld      a,13                    ; MODE: block 0, the timer and alarm bits kept
        out     (0B4h),a
        in      a,(0B5h)
        and     0Ch                     ; keep the timer and alarm enables, select block 0
        out     (0B5h),a
        ld      a,11
        call    RTCBCD                  ; the year - 1980
        jr      c,.unk                  ; CY: the chip answers no digits (no clock chip, or
        ld      l,a                     ; an unset one): the PGN date becomes ????.??.??
        ld      h,0
        ld      de,1980
        add     hl,de
        ld      de,STRB
        call    DEC16
        ld      c,9                     ; the month 1-12
        ld      b,13
        call    .two
        jr      c,.unk
        ld      c,7                     ; the day 1-31
        ld      b,32
        call    .two
        ret     nc
.unk:   ld      hl,RTCUNK
        ld      de,STRB
        ld      bc,11
        ldir
        ret
; ".NN" for register pair C (1 .. B-1 allowed): CY = out of range
.two:   ld      a,'.'
        ld      (de),a
        inc     de
        ld      a,c
        push    de
        call    RTCBCD
        pop     de
        ret     c
        or      a
        scf                             ; 0 is no month or day: unknown
        ret     z
        cp      b
        ccf
        ret     c
        call    DEC2
        or      a
        ret
; RTCBCD: A = 10 x register A+1 + register A (0-99); CY = a digit above 9
;   Clobbers: AF, DE.
RTCBCD: ld      e,a
        inc     a                       ; the tens digit sits in the next register (E + 1)
        out     (0B4h),a
        in      a,(0B5h)
        and     0Fh
        cp      10                      ; a nibble above 9 is not BCD: CY
        ccf
        ret     c
        ld      d,a
        add     a,a                     ; tens x 10: (x 4 + x) x 2
        add     a,a
        add     a,d
        add     a,a
        ld      d,a
        ld      a,e
        out     (0B4h),a
        in      a,(0B5h)
        and     0Fh
        cp      10
        ccf
        ret     c
        add     a,d
        ret
RTCUNK: DB      "????.??.??", 0
