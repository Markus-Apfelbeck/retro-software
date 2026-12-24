; files.asm: files on a disk of Disk Extended Color BASIC. For loader.asm and disk.asm.
;
; Sources: directory, allocation table and granules: Tandy, "Color Computer Disk System", pp. 58-59; the routine DSKCON: pp. 60-61. The
; disk ROM is called through the two addresses at $C004 and $C006 that the manual gives, and at no other place.
; Before the include: DBUF, FATBUF = two buffers of 256 bytes. BASIC's own low memory must be at $0000, DP = 0.
DIRTRK  EQU 17

; DSKIO: A = 2 read, 3 write; the sector SECT of the track TRACK of drive 0 at BUFP. Three tries. Z set: done; else B = the status.
DSKIO   STA OPER
        LDA #3
        STA TRIES
DK1     LDX $C006
        LDA OPER
        STA ,X
        CLR 1,X
        LDA TRACK
        STA 2,X
        LDA SECT
        STA 3,X
        LDD BUFP
        STD 4,X
        JSR [$C004]
        ORCC #$50               ; it keeps every register but CC (p. 61), so it may have let interrupts in
        LDX $C006
        LDB 6,X
        BEQ DK9
        BITB #$C0               ; no disk or write protected: no use trying
        BNE DK9
        DEC TRIES
        BNE DK1
DK9     TSTB
        RTS

; FIND: the file FNAME (11 characters) in the directory. A = 0 found: DBUF holds its sector DIRSEC, X = its entry; 1 not there, FREESEC and
; FREEPOS = a free entry (FREESEC 0: none); 2 the disk cannot be read.
FIND    CLR FREESEC
        LDA #DIRTRK
        STA TRACK
        LDA #3
        STA DIRSEC
FD1     LDA DIRSEC
        STA SECT
        LDX #DBUF
        STX BUFP
        LDA #2
        BSR DSKIO
        BNE FDERR
        LDX #DBUF
FD2     LDA ,X                  ; 0 deleted, $FF never used, nor any after it
        BEQ FD3
        CMPA #$FF
        BEQ FD3
        LDY #FNAME
        LDB #0
FD2A    LDA B,X
        CMPA B,Y
        BNE FD4
        INCB
        CMPB #11
        BNE FD2A
        CLRA
        RTS
FD3     TST FREESEC
        BNE FD3A
        LDB DIRSEC
        STB FREESEC
        STX FREEPOS
FD3A    TSTA
        BNE FDNONE
FD4     LEAX 32,X
        CMPX #DBUF+256
        BNE FD2
        INC DIRSEC
        LDA DIRSEC
        CMPA #12
        BNE FD1
FDNONE  LDA #1
        RTS
FDERR   LDA #2
        RTS

; GETFAT: the allocation table to FATBUF. Z set: done.
GETFAT  LDA #DIRTRK
        STA TRACK
        LDA #2
        STA SECT
        LDX #FATBUF
        STX BUFP
        LDA #2
        JMP DSKIO

; PLACE: TRACK and SECT of the first sector of granule A.
PLACE   LDB #1
        LSRA                    ; two granules a track
        BCC PL1
        LDB #10
PL1     CMPA #DIRTRK            ; the directory's track lies between
        BLO PL2
        INCA
PL2     STA TRACK
        STB SECT
        RTS

; READF: the file at the directory entry X to memory from BUFP on. After every sector OUTSEC is called; it moves BUFP on.
; A = 0 done, 2 not readable.
READF   LDA 13,X
        STA GRAN
        LDX BUFP
        STX KEEPP
        BSR GETFAT
        BNE FDERR
        LDX KEEPP
        STX BUFP
        LDA #68                 ; a chain is not longer
        STA CHAIN
RF1     LDA GRAN
        CMPA #67
        BHI FDERR
        LDX #FATBUF
        LDB A,X
        STB NEXTG
        CMPB #$C0
        BHS RF2
        LDB #9
RF2     ANDB #$3F
        STB LEFT
        BEQ RF4
        BSR PLACE
RF3     LDA #2
        JSR DSKIO
        BNE FDERR
        JSR OUTSEC
        INC SECT
        DEC LEFT
        BNE RF3
RF4     LDA NEXTG
        STA GRAN
        CMPA #$C0
        BHS RF9
        DEC CHAIN
        BNE RF1
        JMP FDERR
RF9     CLRA
        RTS

OPER    RMB 1
TRIES   RMB 1
TRACK   RMB 1
SECT    RMB 1
BUFP    RMB 2
KEEPP   RMB 2
DIRSEC  RMB 1
FREESEC RMB 1
FREEPOS RMB 2
GRAN    RMB 1
NEXTG   RMB 1
LEFT    RMB 1
CHAIN   RMB 1
