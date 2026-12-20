;==============================================================================
; disk.asm - the program's disk in FD1: games written and loaded, languages loaded
;
; What is written: a game into one of eight tracks of the program's own disk (fdc.inc), and nothing else ever. Before
; anything is written the disk's label is read, so no other disk in the drive is touched, and a game already there is
; replaced only after a question. A write-protected disk serves for everything but writing.
;
; The disk can be changed while the question stands, or while the game is written. So the program looks again before
; every record it writes and before every new try (PLACE): before the first record at the label and at the place as the
; question saw it; later at the place's first record, which is then the new game's header. A change of the drive's READY
; seen by the controller after that look refuses the write (FDRAIN). 2026.1 looked only before the question, and wrote
; seven records of the chosen place's track to a disk put in while it stood (calcsim #4670; revision 2 cures it).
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
WHDR    EQU     WORK + WSIZE            ; the place's first record as the question saw it
WCHK    EQU     WHDR + 256              ; what PLACE reads
        ASSERT  WCHK + 256 <= WORK + 0C00h && STRMAX <= 0C00h   ; (the depth planes of sub-table 0 begin at 8C00h)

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

; DREAD: B records from DREC of track DTRK to HL. CY = an error, A = its message. Clobbers all main registers.
; (A game is written by PUTGAME, a record at a time.)
DREAD:  ld      a,46h                   ; READ DATA, MFM
        ld      (DCMD),a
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

; DIO: one record, five tries. DIO.n: A tries.
DIO:    ld      a,5
.n:     ld      (DTRIES),a
        ld      (DBUF),hl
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
        call    FDRAIN                  ; a write: refused when READY changed after PLACE looked
        ret     c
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
        ld      a,b
        call    FNOTE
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

; FDRAIN: the controller's waiting interrupts taken, a change of READY among them noted (FNOTE). CY for a write (WRITE
; DATA) when DCHG is set: the disk may have been changed after PLACE looked; DRES's ST1 is cleared, so that DIO does not
; take it for write protection. While it waits for a command the controller watches READY and reports each change (DS,
; "polling"). Clobbers AF, BC, DE.
FDRAIN: ld      a,08h                   ; SENSE INTERRUPT STATUS
        call    FPUT
        call    FGET
        cp      80h                     ; "invalid": none waits
        jr      z,.d1
        ld      b,a
        call    FGET
        ld      a,b
        call    FNOTE
        jr      FDRAIN
.d1:    ld      a,(DCMD)
        and     1                       ; (45h WRITE DATA, 46h READ DATA)
        ret     z
        ld      a,(DCHG)
        or      a
        ret     z
        xor     a
        ld      (DRES + 1),a
        scf
        ret
; FNOTE: A = an ST0 of SENSE INTERRUPT STATUS; a change of READY (IC = 11) sets DCHG. Clobbers AF.
FNOTE:  and     0C0h
        cp      0C0h
        ret     nz
        ld      (DCHG),a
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
.again: call    SLOTREC
        ld      hl,WORK
        ld      b,1
        call    DREAD
        jp      c,DFAIL
        ld      hl,WORK                 ; the place as the question sees it, for PLACE
        ld      de,WHDR
        ld      bc,256
        ldir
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
        call    PUTGAME
        ret     c                       ; refused or failed: the message is shown, the disk closed
        jp      z,.again                ; another copy of the program's disk: its place is read and asked about anew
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

; PUTGAME: WORK's seven records to the place, each after PLACE has found in the drive the disk the question was about, and
; each read back and compared at once. A record that fails (PLACE cannot read the disk, the write fails, or the record does not
; read back as written) is tried again, five times in all, and PLACE looks before each try; so a disk taken out and put back
; within about a second is still written, as by 2026.1. NC NZ: written. NC Z: before the first record the place differs from
; the one the question saw (another copy of the program's disk), nothing written. CY: refused or failed, the message shown,
; everything closed. Clobbers all registers.
PUTGAME:
        ld      a,1
        ld      (PREC),a
.rec:   ld      a,5
        ld      (PTRY),a
.try:   call    PLACE
        ret     c                       ; another disk, or the place changed during the writing
        or      a
        jr      z,.wr
        dec     a
        ret     z                       ; (NC Z) the place differs before the first record: ask again
        jr      .fail                   ; the disk could not be read
.wr:    ld      a,(DSLOT)
        ld      (DTRK),a
        ld      a,45h                   ; WRITE DATA, MFM
        call    .one
        jr      nc,.rd
        cp      S_PROT
        jp      z,DFAIL
        jr      .fail
.rd:    ld      a,46h                   ; READ DATA: the record as the disk has it
        ld      hl,WCHK
        call    .one2
        jr      c,.fail
        call    .ptr
        ex      de,hl
        ld      hl,WCHK
        ld      b,0
        call    SAME
        jr      z,.next
.fail:  ld      hl,PTRY
        dec     (hl)
        jr      nz,.try
        ld      a,S_DERR
        jp      DFAIL
.next:  ld      hl,PREC
        inc     (hl)
        ld      a,(hl)
        cp      WSIZE / 256 + 1
        jr      c,.rec
        or      a                       ; NC NZ
        ret
; .one: the command A on the record PREC of track DTRK, from or to WORK's record; .one2: to or from HL. One try: the next
; comes after PLACE. CY = an error, A = its message. Clobbers all registers.
.one:   push    af
        call    .ptr
        pop     af
.one2:  ld      (DCMD),a
        ld      a,(PREC)
        ld      (DREC),a
        ld      a,1
        jp      DIO.n
; .ptr: HL = WORK's record PREC (WORK + (PREC - 1) * 256). Clobbers AF.
.ptr:   ld      a,(PREC)
        dec     a
        add     a,WORK >> 8
        ld      h,a
        ld      l,0
        ret

; PLACE: is the disk in the drive the one the question was about? Before the first record the label, and the place's first
; record against WHDR. Before the second the label again (the first record may have gone to a disk changed while it was
; written), and the place's first record against WORK's header, which the first record put there. From the third record
; on that header alone tells the disk. DCHG is cleared first: a change of READY after this look refuses the write
; (FDRAIN). A = 0: the same. A = 1: before the first record the place differs. A = 2: the disk could not be read (a failed
; try for PUTGAME). NC in these three. CY: the message shown (another disk; the place changed during the writing),
; everything closed. Clobbers all registers.
PLACE:  xor     a
        ld      (DCHG),a
        ld      a,(PREC)
        cp      3
        jr      nc,.p0
        xor     a
        ld      (DTRK),a                ; track 0, record 2: the label
        ld      a,2
        ld      (DREC),a
        ld      hl,WCHK
        ld      b,1
        call    DREAD
        jr      c,.rerr
        ld      hl,T_LABEL
        ld      de,WCHK
        ld      b,T_LABEND - T_LABEL
        call    SAME
        jp      nz,DOPEN.no
.p0:    ld      de,WHDR
        ld      a,(PREC)
        dec     a
        jr      z,.p1
        ld      de,WORK
.p1:    push    de
        call    SLOTREC
        ld      hl,WCHK
        ld      b,1
        call    DREAD
        pop     de
        jr      c,.rerr
        ld      hl,WCHK
        ld      b,0                     ; 256 bytes
        call    SAME
        jr      nz,.diff
        xor     a                       ; 0, NC
        ret
.diff:  ld      a,(PREC)
        cp      1
        ld      a,S_DERR
        jp      nz,DFAIL
        ld      a,1                     ; (NC from CP 1 with PREC = 1)
        ret
.rerr:  ld      a,2
        or      a
        ret
; SAME: Z = the B bytes at HL and at DE are equal (B = 0: 256). Clobbers AF, B, DE, HL.
SAME:   ld      a,(de)
        cp      (hl)
        ret     nz
        inc     hl
        inc     de
        djnz    SAME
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
