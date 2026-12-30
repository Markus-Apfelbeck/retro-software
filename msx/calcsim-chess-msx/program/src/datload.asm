;==============================================================================
; datload.asm - the engine's data files: the K+P v K bitbase and the book
;
; KPKA.BIN (the KPK bitbase, the pawn side to move) and KPKD.BIN (the defender
; to move), 12,288 bytes each, computed by engine/tools/kpkgen.py at every
; build, and BOOK.BIN (the opening book, 1,472 bytes, CalcSim Chess C64's book in the
; engine's format, engine/data/book-sound.bin). The engine holds two mapper segments for them after
; its table's (ENG_DATA 0127h): A = 1 / 2 / 3, B = 0 asks (CY: no segment, e.g.
; with "keep page 2"; else A = the segment, HL = the load address: 8000h for
; the KPK files, B000h for the book, which shares the second segment after
; kpk-d); the file goes there; B = 1 then says it is loaded (for the book CY =
; its header is wrong: not used). The KPK tables are used once both are loaded,
; the book at once. Not loading a file switches it off.
;
; This program lives in page 2, so the segment cannot be mapped there while
; page-2 code runs: each 4 KB block is read through BDOS into ENGBUF (page 3),
; summed, and copied by KCOPY, ten bytes of code put into page 3 at start,
; which maps the segment, copies and maps UISEG back, interrupts off (DSKCALL
; returns with them off). A file that is missing, unreadable, longer or
; shorter than the one built with this program, or whose 16-bit byte sum differs from it
; (build.sh takes both into gen/engine.inc) is not reported to the engine. A
; longer file stops before its excess block is copied, and a load address
; whose file would pass C000h is refused, so nothing outside the file's room
; in the segment is written. A disk error ends the file the same way (DSKCALL
; keeps the disk ROM's error exits for itself).
;
; TABLES.BIN (XAVERIV; id 4, at 8000h of a segment of its own) holds Xaver IV's piece-square tables for the root's pawns
; and kings, and the routine that fills the engine's value pages from them once a search (xaver/engine/src/rtb.asm). It
; is made for one engine build: this program knows its length and sum, and nothing else guards the pair. The engine
; refuses the question when its mapper has no segment left (a 64 KB machine); it then plays with its plain tables, as it
; does when the file is missing, damaged or not staged (a loader's start of the cartridge, fshim.asm). RTST says which,
; for the help page.
;
; Where it runs (XAVERIV). The resident part has no room for TABLES.BIN's share of this file, and all of it is needed
; only once. So it stands with the start-up code, waits in VRAM behind avg.asm's code (AVPUT) and runs from the text line
; buffer, which nobody draws with between the title's two status lines (main.asm).
;
; DATLOAD runs once, after ENGSTART and before the title's wait (main.asm), so
; the disk motor stops during the title's 3 s, under the BIOS's interrupt.
; Measured on 11 Dec 2026: the three files take 153 frames on the NMS 8245
; and 211 on the FS-A1ST; the disk's rotation bounds it, not the CPU (a byte
; sum cut from 57 to 40 T a byte changed nothing, and spreading the blocks
; over the disk only moved the time within the noise).
;
; The network (XNET). A mapper with four free segments or more plays another engine, NETENG.BIN: its search with the network's evaluation,
; whose rows and routine are NETA, NETB and NETR.BIN (ENG_DATA ids 5 to 7). With less memory everything is as it was. The engine started
; from CHESSENG.BIN counts the segments; NETENG.BIN is then read over it, at 0100h, and started in its place. It has no evaluation of its
; own, so if one of the four files is damaged or missing, CHESSENG.BIN is read again and started again. When NETENG.BIN itself
; is missing (a loader's start of the cartridge: not staged), nothing has been overwritten and the first engine plays on.
;==============================================================================

DLCH    EQU ENGCHK              ; 4 KB read at a time into ENGLOAD's buffer (C000h-CFFFh:
DLBUF   EQU ENGBUF              ; the game buffers and the board mirror, all set up
                                ; afterwards by GAMEINI's ENG_NEW)

        IF XAVERIV
DLCODE  EQU TB
DLSRC:
        DISP    DLCODE
        ENDIF
; the files: the ENG_DATA id, the bit in DLIN, the FCB name, the length, the sum
DLTAB:  DB      1, 1, "KPKA    BIN"     ; per file: the ENG_DATA id, its bit in DLIN, the FCB name,
        DW      KPKLENA, KPKSUMA        ; the expected length and 16-bit byte sum (gen/engine.inc)
        DB      2, 2, "KPKD    BIN"
        DW      KPKLEND, KPKSUMD
        DB      3, 4, "BOOK    BIN"
        DW      BOOKLEN, BOOKSUM
        IF XAVERIV
        DB      4, 8, "TABLES  BIN"
        DW      TABLEN, TABSUM
        ENDIF
DLTABE:
DLTSZ   EQU 17
        IF XNET
DLNET:  DB      0, 10h, "NETENG  BIN"   ; id 0: an engine, to 0100h
        DW      NENGLEN, NENGSUM
        DB      5, 20h, "NETA    BIN"
        DW      NETALEN, NETASUM
        DB      6, 40h, "NETB    BIN"
        DW      NETBLEN, NETBSUM
        DB      7, 80h, "NETR    BIN"
        DW      NETRLEN, NETRSUM
DLPLN:  DB      0, 10h, "CHESSENGBIN"
        DW      E_FILEEND - E_API_TAB, ENGSUM
        ENDIF

; DATLOAD: load the data files of DLTAB (the KPK bitbase halves, the opening
; book), as described above.
DATLOAD:
        ld      hl,KCOPYS               ; KCOPY into page 3: it maps a segment over page 2, where
        ld      de,KCOPY                ; this code lives, so it cannot run from here
        ld      bc,KCOPYE - KCOPYS
        ldir
        IF XNET
        ld      a,(ESEGN)
        cp      4
        jr      c,.plain
        ld      hl,DLNET
        ld      b,1
        call    DLRUN
        ld      a,(DLIN)
        or      a
        jr      nz,.start
        ld      a,(DLDST + 1)           ; not one block read: the first engine is still whole
        dec     a
        jr      z,.plain
        jr      .again
.start: call    ENGSTART
        ld      hl,DLNET + DLTSZ
        ld      b,3
        call    DLRUN
        ld      a,(DLIN)
        cp      0F0h
        jr      nz,.again
        ld      a,3
        ld      (RTST),a
        ld      hl,DLTAB                ; the bitbase and the book
        ld      b,3
        jr      DLRUN
.again: xor     a
        ld      (DLIN),a
        ld      hl,DLPLN
        ld      b,1
        call    DLRUN
        ld      a,(DLIN)
        or      a
        jr      nz,.first
        ld      (ENGOK),a               ; (A = 0) no engine at all: the title says so
        ret
.first: call    ENGSTART
.plain: ld      hl,"I" + 256 * "V"      ; the name of the engine that plays (panel.asm NAMEF)
        ld      (NAMEIV),hl
        xor     a
        ld      (NAMEIV + 2),a
        ENDIF
        ld      hl,DLTAB
.f:     ld      (DLENT),hl
        call    DLFILE
        ld      hl,(DLENT)
        ld      de,DLTSZ
        add     hl,de
        ld      a,l
        cp      LOW DLTABE
        jr      nz,.f
        IF XAVERIV
        ld      a,(DLIN)
        and     8
        ret     z                       ; RTST stays 0 (no file, or a damaged one) or 1 (.noseg)
        ld      a,2
        ld      (RTST),a
        ENDIF
        ret

        IF XNET
; DLRUN: the files of B entries from HL on
DLRUN:  push    bc
        ld      (DLENT),hl
        call    DLFILE
        ld      hl,(DLENT)
        ld      de,DLTSZ
        add     hl,de
        pop     bc
        djnz    DLRUN
        ret
        ENDIF

; DLFILE: the file of the entry at DLENT
;   Clobbers: all registers (outside code is called).
DLFILE: ld      ix,(DLENT)
        ld      a,(ix+0)                ; A = the file id, B = 0: ask
        IF XNET
        ld      hl,E_API_TAB
        or      a
        ld      a,(UISEG)               ; an engine: page 2 stays as it is for the copy
        jr      z,.got
        ld      a,(ix+0)
        ENDIF
        ld      b,0
        ENGCALL A_DATA                  ; its segment and load address
        IF XAVERIV
        jp      c,.noseg                ; the engine holds none for it
        ELSE
        ret     c                       ; the engine holds none for it
        ENDIF
.got:   ld      (DLSEG),a
        ld      (DLDST),hl
        ld      ix,(DLENT)
        ld      e,(ix+13)               ; the end must stay in page 2
        ld      d,(ix+14)
        add     hl,de
        ret     c
        ld      a,h                     ; the file must end at or below C000h: a load address
        cp      0C1h                    ; from the engine and a length from the table, checked
        ret     nc
        cp      0C0h
        jr      nz,.in
        ld      a,l
        or      a
        ret     nz
.in:    ld      (DLEND),hl
        ld      hl,(DLENT)
        inc     hl
        inc     hl
        call    DKNAME
        ld      de,FCB
        ld      c,0Fh                   ; open
        call    DSKCALL
        or      a
        jp      nz,.back                ; no file, or a disk error
        ld      de,DLBUF
        call    DKRND
        ld      hl,0
        ld      (DLSUM),hl
.blk:   ld      hl,DLCH
        ld      de,FCB
        ld      c,27h                   ; random block read: HL = the bytes read
        call    DSKCALL
        ld      a,(DKHIT)
        or      a
        jp      nz,.close               ; a disk error: not reported
        ld      bc,(DKHL)
        ld      a,b                     ; no bytes read: the end of the file
        or      c                       ; (each block is up to 4 KB, the buffer at C000h)
        jr      z,.eof
        ld      hl,(DLDST)              ; longer than the file should be: stop
        add     hl,bc
        ld      de,(DLEND)
        scf
        sbc     hl,de                   ; HL - DE - 1 >= 0: past the end
        jr      nc,.close
        push    bc
        ld      hl,DLBUF
        ld      de,(DLSUM)
        dec     bc                      ; BC = n (1-4096) as DJNZ counts: B = the low
        inc     b                       ; byte + 1 (0 = 256), C = the high byte + 1
        ld      a,b
        ld      b,c
        ld      c,a
        inc     b                       ; two nested DJNZ counts for up to 4,096 bytes
        ld      a,e
.sum:   add     a,(hl)                  ; about 40 T a byte (57 before, 11 Dec)
        jr      nc,.s1
        inc     d
.s1:    inc     hl
        djnz    .sum
        dec     c
        jr      nz,.sum
        ld      e,a
        ld      (DLSUM),de
        pop     bc
        IF XNET
        call    RAMIN                   ; an engine goes to page 0, where the disk call has left the ROM
        ENDIF
        ld      hl,DLBUF
        ld      de,(DLDST)
        ld      a,(DLSEG)
        call    KCOPY                   ; page 3 -> the segment, interrupts off (KCOPY)
        ld      (DLDST),de
        jr      .blk
.eof:   ld      hl,(DLDST)              ; the whole file, and its sum
        ld      de,(DLEND)
        or      a
        sbc     hl,de                   ; exactly the expected length ...
        jr      nz,.close
        ld      ix,(DLENT)
        ld      hl,(DLSUM)
        ld      e,(ix+15)
        ld      d,(ix+16)
        sbc     hl,de                   ; (CY = 0 from the compare above)
        jr      nz,.close               ; ... and the expected sum, or the engine is not told
        ld      a,1
        ld      (DLOKF),a
.close: ld      de,FCB
        ld      c,10h                   ; close
        call    DSKCALL
.back:  di
        call    RAMIN                   ; the disk calls left the ROMs in pages 0 and 1
        ei
        ld      a,(DLOKF)
        or      a
        ret     z
        xor     a
        ld      (DLOKF),a
        ld      ix,(DLENT)
        IF XNET
        ld      a,(P1SEG)               ; (id 7 wants to know the segment of the engine's RAM)
        ld      c,a
        ld      a,(ix+0)
        or      a
        jr      z,.eng
        ELSE
        ld      a,(ix+0)
        ENDIF
        ld      b,1
        ENGCALL A_DATA                  ; loaded (the book: CY = a wrong header)
        ret     c
.eng:
        ld      ix,(DLENT)
        ld      a,(DLIN)                ; one bit per file reported loaded
        or      (ix+1)
        ld      (DLIN),a
        IFDEF   KPKVFY                  ; test build: the segment read back through page 1
        ld      a,(DLSEG)               ; (the engine's RAM, switched away for the sum)
        di
        out     (0FDh),a
        ld      hl,(DLEND)              ; the file's place, seen in page 1
        ld      e,(ix+13)
        ld      d,(ix+14)
        ld      b,d
        ld      c,e
        or      a
        sbc     hl,de
        res     7,h
        set     6,h
        ld      de,0
.v:     ld      a,(hl)
        add     a,e
        ld      e,a
        jr      nc,.v1
        inc     d
.v1:    inc     hl
        dec     bc
        ld      a,b
        or      c
        jr      nz,.v
        ld      a,(P1SEG)
        out     (0FDh),a
        ei
        ld      a,(ix+0)
        add     a,a
        ld      hl,DLVS - 2
        add     a,l
        ld      l,a
        jr      nc,.v2
        inc     h
.v2:    ld      (hl),e
        inc     hl
        ld      (hl),d
        ENDIF
        ret
        IF XAVERIV
.noseg: ld      hl,(DLENT)
        ld      a,(hl)
        sub     4
        ret     nz
        inc     a
        ld      (RTST),a                ; 1: the tables have no segment
        ret
        ENDIF
        IFDEF   KPKVFY
DLVS:   DW      0, 0, 0         ; the sums read back (KPKA, KPKD, BOOK)
        IF XAVERIV
        DW      0               ; and TABLES
        ENDIF
        ENDIF

; KCOPY's code, put into page 3 (defs.asm KCOPY): A = the segment, HL = from,
; DE = to, BC = bytes; interrupts off
;   Clobbers: AF, BC, DE, HL.
KCOPYS: out     (0FEh),a
        ldir                            ; the segment in page 2 for the copy only, then the
        ld      a,(UISEG)
        out     (0FEh),a                ; program's own segment back
        ret
KCOPYE:
        ASSERT  KCOPYE - KCOPYS <= 10

DLENT:  DW      0
DLSEG:  DB      0
DLOKF:  DB      0
DLIN:   DB      0               ; bit 0 KPKA, bit 1 KPKD, bit 2 BOOK, bit 3 TABLES reported loaded to the engine
DLDST:  DW      0
DLEND:  DW      0
DLSUM:  DW      0
        IF XAVERIV
DLCODEE:
        ENT
DLLEN   EQU     DLCODEE - DLCODE
DLVRAM  EQU     AVVRAM + AVLEN
; The texts of the help line on TABLES.BIN, behind the loader and, unlike it, for good: the language tables' file has no
; room for them (main.asm's ASSERTs), and GETSTR reads a string at any address of VRAM page 0.
        DISP    DLVRAM + DLLEN
XTXT:   INCLUDE "gen/strings-x.inc"
XTXTE:
        ENT
XTLEN   EQU     XTXTE - XTXT
        ASSERT  DLCODEE <= TBEND, "the loader of the data files is longer than the text line buffer"
        ASSERT  $ - AVSRC = AVLEN + DLLEN + XTLEN, "AVPUT copies avg.asm's code, the loader and the texts in one piece"
        ASSERT  XTXTE > DLVRAM, "the loader and the texts leave VRAM page 0"
        ENDIF
