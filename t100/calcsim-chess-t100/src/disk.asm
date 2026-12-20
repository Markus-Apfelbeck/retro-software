;==============================================================================
; disk.asm - the program's disk in FD1: games written and loaded, languages loaded
;
; What is written: a game into one of eight tracks of the program's own disk (fdc.inc), and nothing else ever. Before
; anything is written the disk's label is read, so no other disk in the drive is touched, and a game already there is
; replaced only after a question. A write-protected disk serves for everything but writing.
;
; The controller is the uPD765 without DMA (TR pp.17, 54-57; DS): a byte every 32 us, so interrupts are off for the
; length of a record. Every wait is bounded: without a disk the controller waits for an index hole for ever, and the
; program resets it. The buffer is WORK, sub-table 0 of the engine's table; TTWIPE marks its entries empty afterwards.
;==============================================================================
        INCLUDE "fdc.inc"
WSIZE   EQU     7 * 256                 ; a game: a header record, two records for each of the record's three planes
WMAGIC  EQU     WORK                    ; "CCT100 1"
WSUM    EQU     WORK + 8                ; the sum of the planes' bytes
WVARS   EQU     WORK + 16               ; SAVTAB's variables in order
WHSUM   EQU     WORK + 254              ; the sum of the header's other bytes
        ASSERT  WSIZE <= 0C00h && STRMAX <= 0C00h       ; (the depth planes of sub-table 0 begin at 8C00h)

; TTWIPE: sub-table 0 empty: an entry of depth 0 is none (xaver/engine/src/tt.asm, TTCLR). Clobbers BC, DE, HL.
TTWIPE: ld      hl,WORK + 0C00h
        ld      de,WORK + 0C01h
        ld      bc,1FFh
        ld      (hl),0
        ldir
        ret

; DOPEN: the motor on and up to speed, the clocks stopped, the disk's label checked. CY = not our disk or not readable,
; the message shown and everything closed. Clobbers all registers.
DOPEN:  ld      a,0FFh
        ld      (RUNSIDE),a
        ld      a,40h
        out     (FD_CTRL),a
        ld      b,TPS                   ; a second
        call    WAITT
        xor     a
        ld      (DTRK),a
        ld      a,2
        ld      (DREC),a
        ld      hl,WORK
        ld      b,1
        call    DREAD
        jr      c,DFAIL
        ld      hl,T_LABEL
        ld      de,WORK
        ld      b,T_LABEND - T_LABEL
.o1:    ld      a,(de)
        cp      (hl)
        jr      nz,.no
        inc     hl
        inc     de
        djnz    .o1
        or      a
        ret
.no:    call    DCLOSE
        ld      a,S_NOTOURS
        ld      e,S_NOTOUR2
        call    MSG2
        scf
        ret
T_LABEL: DB     "CalcSim Chess T100 "
T_LABEND:
; DFAIL: A = a message: everything closed, the message, CY. DCLOSE: the motor off, the table's entries empty, the clock
; on again. Clobber all registers.
DFAIL:  push    af
        call    DCLOSE
        pop     af
        call    MSG
        scf
        ret
DCLOSE: xor     a
        out     (FD_CTRL),a
        call    TTWIPE
        jp      CLKSET

; DREAD, DWRITE: B records from DREC of track DTRK to or from HL. CY = an error, A = its message.
; Clobber all main registers.
DWRITE: ld      a,45h                   ; WRITE DATA, MFM
        jr      DREAD.d0
DREAD:  ld      a,46h                   ; READ DATA, MFM
.d0:    ld      (DCMD),a
.d1:    push    bc
        push    hl
        call    DIO
        pop     hl
        pop     bc
        ret     c
        inc     h
        ld      a,(DREC)
        inc     a
        ld      (DREC),a
        djnz    .d1
        or      a
        ret

; DIO: one record, five tries
DIO:    ld      (DBUF),hl
        ld      a,5
        ld      (DTRIES),a
        ld      a,(DTRK)                ; the command's bytes
        srl     a
        inc     a
        ld      (DCMD + 2),a
        ld      a,0
        rla
        ld      (DCMD + 3),a
        add     a,a
        add     a,a
        ld      (DCMD + 1),a
        ld      hl,T_CMD
        ld      de,DCMD + 5
        ld      bc,4
        ldir
        ld      a,(DREC)
        ld      (DCMD + 4),a
.try:   ld      (DSP),sp                ; FPUT and FGET leave through here when the controller does not answer
        call    .once
        ei
        ret     nc
.bad:   ld      a,(DRES + 1)            ; ST1 bit 1: the disk is write-protected
        bit     1,a
        ld      a,S_PROT
        scf
        ret     nz
        ld      hl,DTRIES
        dec     (hl)
        ld      a,S_DERR
        scf
        ret     z
        ld      (DSP),sp
        ld      a,07h                   ; RECALIBRATE, drive 0, and once more
        call    FPUT
        xor     a
        call    FPUT
        call    FSENSE
        jr      .try
.once:  ld      a,0Fh                   ; SEEK
        call    FPUT
        ld      hl,DCMD + 1
        ld      b,2
        call    FSEND
        call    FSENSE
        ld      b,2                     ; the head settles (15 ms at least)
        call    WAITT
        di
        out     (FD_TCOFF),a
        ld      hl,DCMD
        ld      b,9
        call    FSEND
        ld      hl,(DBUF)
        ld      bc,FD_DATA              ; B = 0: 256 bytes
        ld      de,0                    ; the bound: 65,536 polls, about a second
        ld      a,(DCMD)
        rrca
        jr      c,.wr
.r1:    in      a,(FD_STAT)
        rla
        jr      nc,.r2
        and     40h                     ; (bit 5: the execution phase)
        jr      z,.end
        ini
        jr      nz,.r1
        jr      .tc
.r2:    dec     de
        ld      a,d
        or      e
        jr      nz,.r1
        jr      DTMO
.wr:    in      a,(FD_STAT)
        rla
        jr      nc,.w2
        and     40h
        jr      z,.end
        outi
        jr      nz,.wr
.tc:    out     (FD_TCON),a
.end:   ei
        ld      hl,DRES                 ; ST0 ST1 ST2 C H R N
        ld      b,7
.e1:    call    FGET
        ld      (hl),a
        inc     hl
        djnz    .e1
        ld      a,(DRES)
        and     0C0h
        ret     z
        scf
        ret
.w2:    dec     de
        ld      a,d
        or      e
        jr      nz,.wr
; DTMO: the controller does not answer: reset (control bit 7), then SPECIFY as the ROM does (03 3F 03)
DTMO:   ld      sp,(DSP)
        ld      a,0C0h
        out     (FD_CTRL),a
        ld      a,40h
        out     (FD_CTRL),a
        ei
        xor     a
        ld      (DRES + 1),a
        ld      a,(DTRIES)              ; (should it not answer even now: the end)
        dec     a
        jr      z,.out
        ld      hl,T_SPEC
        ld      b,3
.s1:    ld      a,(hl)
        inc     hl
        out     (FD_DATA),a
        push    bc
        ld      b,1
        call    WAITT
        pop     bc
        djnz    .s1
        jp      DIO.bad
.out:   ld      a,S_DERR
        scf
        ret
T_CMD:  DB      1, 16, 0Eh, 0FFh        ; N, EOT, GPL, DTL
T_SPEC: DB      03h, 3Fh, 03h

; FSENSE: SENSE INTERRUPT STATUS until the seek has ended. Clobbers AF, BC, DE.
FSENSE: ld      c,0                     ; (256 ticks at most: 4 s)
.s1:    ld      b,1
        call    WAITT
        dec     c
        jr      z,DTMO
        ld      a,08h
        call    FPUT
        call    FGET
        cp      80h
        jr      z,.s1
        ld      b,a
        call    FGET
        bit     5,b
        jr      z,.s1
        ret
; FSEND: B bytes from HL
FSEND:  ld      a,(hl)
        inc     hl
        call    FPUT
        djnz    FSEND
        ret
; FPUT, FGET: a byte to or from the controller, waited for at most 0.8 s. FPUT clobbers AF, DE; FGET too.
FPUT:   push    af
        ld      de,0
.p1:    in      a,(FD_STAT)
        and     0C0h
        cp      80h
        jr      z,.p2
        dec     de
        ld      a,d
        or      e
        jr      nz,.p1
        jr      DTMO
.p2:    pop     af
        out     (FD_DATA),a
        ret
FGET:   ld      de,0
.g1:    in      a,(FD_STAT)
        and     0C0h
        cp      0C0h
        jr      z,.g2
        dec     de
        ld      a,d
        or      e
        jr      nz,.g1
        jp      DTMO
.g2:    in      a,(FD_DATA)
        ret

; SUM: DE = the sum of the BC bytes at HL. Clobbers AF, BC, HL.
SUM:    ld      de,0
.s1:    ld      a,(hl)
        add     a,e
        ld      e,a
        jr      nc,.s2
        inc     d
.s2:    inc     hl
        dec     bc
        ld      a,b
        or      c
        jr      nz,.s1
        ret

;------------------------------------------------------------------------------
; LOADLANG - A = a language: its texts from the disk into STRTAB; the old ones stay when that fails
;------------------------------------------------------------------------------
LOADLANG:
        push    af
        ld      a,S_LOADING
        call    MSG
        call    DOPEN
        jr      c,.no
        pop     af
        push    af
        add     a,T_LANG
        ld      (DTRK),a
        ld      a,1
        ld      (DREC),a
        ld      hl,WORK
        ld      b,STRMAX / 256
        call    DREAD
        jr      c,.err
        ld      hl,WORK + 2
        ld      bc,STRMAX - 2
        call    SUM
        ld      hl,(WORK)
        or      a
        sbc     hl,de
        ld      a,S_DERR
        jr      nz,.err
        ld      hl,WORK
        ld      de,STRTAB
        ld      bc,STRMAX
        di                              ; (the tick shows texts too)
        ldir
        pop     af
        ld      (LANG),a
        ei
        jp      DCLOSE
.err:   call    DFAIL
.no:    ld      b,2 * TPS               ; the message for two seconds
        call    WAITT
        pop     af
        ret

;------------------------------------------------------------------------------
; WRITEG, LOADG - the keys W and L
;------------------------------------------------------------------------------
; ASKSLOT: A = the question -> DTRK, or CY (ESC)
ASKSLOT:
        call    MSG
.a1:    call    GETKEY
        cp      K_ESC
        scf
        ret     z
        sub     '1'
        cp      NSLOTS
        jr      nc,.a1
        add     a,T_SLOTS
        ld      (DSLOT),a
        or      a
        ret
; SLOTREC: record 1 of the slot
SLOTREC:
        ld      a,(DSLOT)
        ld      (DTRK),a
        ld      a,1
        ld      (DREC),a
        ret
; ISGAME: Z = WORK holds a game's header, whole. Clobbers AF, BC, DE, HL.
ISGAME: ld      hl,T_MAGIC
        ld      de,WMAGIC
        ld      b,8
.i1:    ld      a,(de)
        cp      (hl)
        ret     nz
        inc     hl
        inc     de
        djnz    .i1
        ld      hl,WORK
        ld      bc,254
        call    SUM
        ld      hl,(WHSUM)
        or      a
        sbc     hl,de
        ret
T_MAGIC: DB     "CCT100 1"

WRITEG: ld      a,S_SLOTW
        call    ASKSLOT
        jp      c,SHOWSTAT
        ld      a,S_WAIT
        call    MSG
        call    DOPEN
        ret     c
        call    SLOTREC
        ld      hl,WORK
        ld      b,1
        call    DREAD
        jp      c,DFAIL
        call    ISGAME
        jr      nz,.free
        ld      a,S_USEDQ
        call    MSG
        call    ASKYN
        jr      z,.free
        call    DCLOSE
        jp      SHOWSTAT
.free:  ld      a,S_WRITING
        call    MSG
        ld      hl,WORK                 ; the header
        ld      de,WORK + 1
        ld      bc,255
        ld      (hl),0
        ldir
        ld      hl,T_MAGIC
        ld      de,WMAGIC
        ld      bc,8
        ldir
        xor     a
        call    SAVVARS
        ld      hl,RECF                 ; the planes
        ld      de,WORK + 256
        call    .pl
        ld      hl,RECT
        call    .pl
        ld      hl,RECI
        call    .pl
        ld      hl,WORK + 256
        ld      bc,WSIZE - 256
        call    SUM
        ld      (WSUM),de
        ld      hl,WORK
        ld      bc,254
        call    SUM
        ld      (WHSUM),de
        call    SLOTREC
        ld      hl,WORK
        ld      b,WSIZE / 256
        call    DWRITE
        jp      c,DFAIL
        call    SLOTREC                 ; read again and compared by its sums
        ld      hl,WORK
        ld      b,WSIZE / 256
        call    DREAD
        jp      c,DFAIL
        call    WHOLE
        ld      a,S_DERR
        jp      nz,DFAIL
        call    DCLOSE
        ld      a,S_WRITTEN
        jp      MSG
.pl:    ld      bc,MAXPL                ; a plane, the rest of its two records 0
        ldir
        ld      bc,200h - MAXPL
.pl1:   xor     a
        ld      (de),a
        inc     de
        dec     bc
        ld      a,b
        or      c
        jr      nz,.pl1
        ret

; WHOLE: Z = the game in WORK is whole. Clobbers AF, BC, DE, HL.
WHOLE:  call    ISGAME
        ret     nz
        ld      hl,WORK + 256
        ld      bc,WSIZE - 256
        call    SUM
        ld      hl,(WSUM)
        or      a
        sbc     hl,de
        ret

; SAVVARS: the game's variables to the header (A = 0) or back (A = 1). Clobbers AF, BC, DE, HL, IX.
SAVVARS:
        ld      (DDIR),a
        ld      ix,SAVTAB
        ld      de,WVARS
.s1:    ld      a,(ix + 0)
        or      a
        ret     z
        ld      c,a
        ld      b,0
        ld      l,(ix + 1)
        ld      h,(ix + 2)
        ld      a,(DDIR)
        or      a
        jr      z,.s2
        ex      de,hl
        ldir
        ex      de,hl
        jr      .s3
.s2:    ldir
.s3:    ld      bc,3
        add     ix,bc
        jr      .s1
        MACRO   SAV var, len
        DB      len
        DW      var
        ENDM
SAVTAB: SAV     NPL, 2
        SAV     NMAX, 2
        SAV     STARTST, 1
        SAV     ENGSIDE, 1
        SAV     TWOPL, 1
        SAV     LEVEL, 1
        SAV     FLIP, 1
        SAV     COUNTD, 1
        SAV     CLKW, 2
        SAV     CLKB, 2
        SAV     STFEN, 96
        DB      0

LOADG:  ld      a,S_SLOTL
        call    ASKSLOT
        jp      c,SHOWSTAT
        ld      a,S_LOADING
        call    MSG
        call    DOPEN
        ret     c
        call    SLOTREC
        ld      hl,WORK
        ld      b,WSIZE / 256
        call    DREAD
        jp      c,DFAIL
        call    WHOLE
        ld      a,S_NOGAME
        jp      nz,DFAIL                ; (the running game is untouched up to here)
        ld      a,1
        call    SAVVARS
        ld      hl,WORK + 256
        ld      de,RECF
        call    .pl
        ld      de,RECT
        call    .pl
        ld      de,RECI
        call    .pl
        call    DCLOSE                  ; before the engine is asked: the table's entries are empty again
        call    REBUILD
        jr      c,.bad
        ld      hl,0
        ld      (FRW),hl                ; (and FRB)
        call    STCLR
        call    NAVSET
        call    REDRAW
        ld      a,S_LOADED
        jp      MSG
.bad:   call    NEWGAME                 ; whole by its sums, but not a game: none of this program's
        ld      a,S_NOGAME
        jp      MSG
.pl:    ld      bc,200h
        ldir
        ret
