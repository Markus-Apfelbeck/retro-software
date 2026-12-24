; disk.asm: the games on the disk. It lies in block $36 and is called at $2000 with the interrupts masked, an HD6309 in emulation mode:
; the disk ROM was written for the 68B09E, whose interrupt frame its NMI entry expects.
;
; In: A = 1 write, 2 read; B = the game's figure as a character; the game at RECORD. Out: A = 0 done, 1 no such game, 2 the disk cannot be read
; or written, 3 the disk is full, 4 it is write protected.
; The disk ROM runs in its own world: block $35 is a copy of BASIC's low memory from the moment of loading, the page $FE00 gets BASIC's
; interrupt entries back, the ROMs are switched on at $8000, the clock is the slow one.
        CPU 6809
        ORG $2000
RSECTS  EQU 4                   ; sectors of a game
DISKOP  STS KEEPS
        LDS #$3F00
        STA WHAT
        STB FNAME+4
        STA >$FFD8              ; 0.89 MHz
        BSR SWAPFE
        LDA #$35
        STA >$FFA0
        LDA #$4C                ; map on, page constant, the disk's select line, 16 KB of ROM inside and 16 KB in the slot
        STA >$FF90
        STA >$FFDE              ; ROMs on
        CLRA
        TFR A,DP
        LDA WHAT
        CMPA #1
        BNE DO1
        BSR WRITEG
        BRA DO2
DO1     JSR FIND
        TSTA
        BNE DO2
        LDY #RECORD
        STY BUFP
        LDA #RSECTS             ; no file may write past the record
        STA ROOM
        JSR READF
DO2     STA WHAT
        CLR >$FF40              ; the motor
        STA >$FFDF
        LDA #$68                ; as the program sets it, with its interrupt
        STA >$FF90
        LDA #$38
        STA >$FFA0
        BSR SWAPFE
        STA >$FFD9
        LDA #$40                ; the engine's page
        TFR A,DP
        LDA WHAT
        LDS KEEPS
        RTS

; SWAPFE: the page $FE00 against the one kept here.
SWAPFE  LDX #$FE00
        LDY #OTHERFE
SW1     LDD ,X
        LDU ,Y
        STD ,Y++
        STU ,X++
        CMPX #$FF00
        BNE SW1
        RTS

OUTSEC  DEC ROOM
        BEQ OS2                 ; the rest goes over the last sector again
        LDD BUFP
        ADDD #256
        STD BUFP
        RTS
OS2     INC ROOM
        RTS

; WRITEG: the game's sectors first, then the allocation table, last the directory: a disk pulled out too early loses nothing.
WRITEG  JSR FIND
        CMPA #2
        BEQ WG9
        STA ISNEW               ; 0: the file is there and keeps its granule
        BNE WG1
        STX FREEPOS
        LDA DIRSEC
        STA FREESEC
        LDA 13,X
        STA MYGRAN
WG1     LDA FREESEC
        BEQ WGFULL
        JSR GETFAT
        LBNE WGERR
        LDX #FATBUF
        TST ISNEW
        BNE WG2
        LDA MYGRAN              ; is it one granule, as this program writes them?
        CMPA #67
        BHI WG2
        LDB A,X
        CMPB #$C0+RSECTS
        BEQ WG4
WG2     CLRA
WG3     LDB A,X
        CMPB #$FF
        BEQ WG3A
        INCA
        CMPA #68
        BNE WG3
WGFULL  LDA #3
WG9     RTS
WG3A    STA MYGRAN
        LDB #$C0+RSECTS
        STB A,X
        LDB #1
        STB ISNEW
WG4     LDA MYGRAN
        JSR PLACE
        LDX #RECORD
        STX BUFP
        LDA #RSECTS
        STA LEFT
WG5     LDA #3
        JSR DSKIO
        BNE WGERR
        LDD BUFP
        ADDD #256
        STD BUFP
        INC SECT
        DEC LEFT
        BNE WG5
        TST ISNEW
        BEQ WG8
        LDX #FATBUF
        LDD #DIRTRK*256+2
        BSR WGPUT
        BNE WGERR
        LDA #DIRTRK             ; the directory's sector again, and the entry
        LDB FREESEC
        STD TRACK
        LDX #DBUF
        STX BUFP
        LDA #2
        JSR DSKIO
        BNE WGERR
        LDX FREEPOS
        LDY #FNAME
        LDB #11
WG6     LDA ,Y+
        STA ,X+
        DECB
        BNE WG6
        LDD #$0100              ; data, binary
        STD ,X++
        LDA MYGRAN
        STA ,X+
        LDD #256                ; bytes in the last sector
        STD ,X++
        LDB #16
WG7     CLR ,X+
        DECB
        BNE WG7
        LDX #DBUF
        LDA #DIRTRK
        LDB FREESEC
        BSR WGPUT
        BNE WGERR
WG8     CLRA
        RTS
WGPUT   STD TRACK               ; and SECT
        STX BUFP
        LDA #3
        JMP DSKIO
WGERR   LDA #2
        BITB #$40
        LBEQ WG9
        LDA #4
        RTS

FNAME   FCC "GAME1   CHS"
WHAT    RMB 1
ROOM    RMB 1
ISNEW   RMB 1
MYGRAN  RMB 1
KEEPS   RMB 2
        INCLUDE "files.asm"
DISKEND EQU *
DBUF    EQU $2C00
FATBUF  EQU $2D00
OTHERFE EQU $2E00               ; BASIC's page $FE00, put here by the loader; the program's while the disk ROM runs
RECORD  EQU $3000
        IF DISKEND>DBUF
        ERROR "disk.asm runs into its buffers"
        ENDIF
