;==============================================================================
; boot.asm - the boot sector: after the T100 Tour's asm/boot.z80 (MIT, this repository), with this program's addresses
;
; What the machine's IPL does with a disk in FD1 (OBS on both ROMs; the Tour's notes): it recalibrates, reads cylinder 1,
; side 0, record 1 to D000h and, if the first byte is F3h (DI), jumps there with interrupts off, the ROM mapped and the
; motor running. This sector loads the stage, switches the motor off and the ROM out and enters the stage with
; BC = the ROM's bytes at 0327h and 0328h (CAh, 12h in the Pasopia's T-BASIC 1.1). A track is read record by record, one
; READ DATA command for each, ended by terminal count, as the ROM and Toshiba's own loaders were seen to read.
;==============================================================================
        DEVICE  NOSLOT64K
        INCLUDE "hw.inc"
        INCLUDE "fdc.inc"
MEMMODE EQU     3Ch                     ; bit 1: all RAM (TR pp.10-13)
        ORG     BOOT
        di                              ; F3h: the byte the IPL looks for
        jr      start
        ASSERT  $ == BOOT_READ
        jp      read
start:  ld      sp,BOOT
        ld      hl,STAGE
        ld      b,1
        ld      e,T_STAGE
        call    read
        ld      a,0
        out     (FD_CTRL),a             ; the motor off (the flags stay)
        jr      c,failed
        ld      bc,(0327h)
        ld      a,2
        out     (MEMMODE),a
        jp      STAGE

; Not read in five tries: the message into the first row of the 36-column text screen the IPL leaves, then stop
failed: out     (V_ADDRH),a             ; A is 0: address high 0, the write signal
        ld      hl,message
        ld      bc,0A01h                ; ten characters, from cell 1 (cell 0 is the row's colour)
.f1:    ld      a,c
        out     (V_ADDRL),a
        ld      a,(hl)
        out     (V_DATA),a
        in      a,(V_STAT)              ; asks for the access, made in the next horizontal retrace
.f2:    in      a,(V_STAT)
        and     V_BUSY
        jr      nz,.f2
        inc     hl
        inc     c
        djnz    .f1
.stop:  jr      .stop

; read: B tracks from track E on to HL. CY = a track was not read in five tries. Clobbers AF, BC, DE, HL.
read:   ld      a,5
        ld      (tries),a
.track: push    hl                      ; kept for another try
        push    de
        push    bc
        ld      a,e
        srl     a                       ; the side into carry
        inc     a
        ld      (cmd + 2),a             ; C
        ld      a,0
        rla
        ld      (cmd + 3),a             ; H
        add     a,a
        add     a,a
        ld      (cmd + 1),a             ; the head, drive 0
        ld      a,0Fh                   ; SEEK, then the same head, drive and cylinder
        call    put
        ld      de,cmd + 1
        ld      b,2
        call    send
        call    sense
        ld      a,1
.rec:   ld      (cmd + 4),a
        out     (FD_TCOFF),a
        ld      de,cmd
        ld      b,9
        call    send
        ld      bc,FD_DATA              ; B = 0: 256 bytes
.wait:  in      a,(FD_STAT)
        rla
        jr      nc,.wait                ; no byte yet
        and     40h                     ; (bit 5 before the shift) the execution phase still?
        jr      z,.over                 ; no: the controller ended the command itself
        ini
        jr      nz,.wait
        out     (FD_TCON),a
.over:  call    get                     ; ST0
        and     0C0h
        push    af
        ld      b,6
.rest:  call    get
        djnz    .rest
        pop     af
        jr      nz,.again
        ld      a,(cmd + 4)
        inc     a
        cp      17
        jr      nz,.rec
        pop     bc
        pop     de
        pop     af                      ; (the kept destination)
        inc     e
        djnz    .track
        or      a
        ret
.again: ld      hl,tries
        dec     (hl)
        pop     bc
        pop     de
        pop     hl
        scf
        ret     z
        jr      .track

; SENSE INTERRUPT STATUS until a seek has ended
sense:  ld      a,08h
        call    put
        call    get
        cp      80h                     ; "invalid": no interrupt is waiting yet
        jr      z,sense
        ld      c,a
        call    get
        bit     5,c
        jr      z,sense
        ret
send:   ld      a,(de)                  ; B command bytes from DE
        inc     de
        call    put
        djnz    send
        ret
put:    push    af
.p1:    in      a,(FD_STAT)
        and     0C0h
        cp      80h
        jr      nz,.p1
        pop     af
        out     (FD_DATA),a
        ret
get:    in      a,(FD_STAT)
        and     0C0h
        cp      0C0h
        jr      nz,get
        in      a,(FD_DATA)
        ret
cmd:    DB      46h, 0, 0, 0, 1, 1, 16, 0Eh, 0FFh       ; READ DATA (MFM): head and drive, C, H, R, N, EOT, GPL, DTL
tries:  DB      0
message: DB     "DISK ERROR"
        DS      BOOT + 100h - $, 0
        SAVEBIN "../build/boot.bin", BOOT, 100h
