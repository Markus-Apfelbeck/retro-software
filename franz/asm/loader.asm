; loader.asm: the file FRANZ/BIN: LOADM"FRANZ":EXEC. It asks which processor is there, reads that processor's program file into the
; blocks $30 to $33, keeps what the disk ROM needs of BASIC's memory, and puts the program where the cartridge's start puts it.
;
; tools/mkdisk.py makes the program files: a table of copies (source block, address at $4000, block, address at $2000, bytes; $FF ends),
; then the bytes.
        CPU 6809
        ORG $3000
LOADER  PSHS D                  ; (The 6309 Book, 4.2)
        FDB $1043
        CMPB 1,S
        PULS D
        BEQ LO2
        LDD #$3633              ; "63"
        STD FNAME+5
LO2     JSR FIND
        TSTA
        BNE LOERR
        LDA #$30
        STA BLOCK
        STA >$FFA2              ; the window at $4000
        LDY #$4000
        STY BUFP
        JSR READF
        TSTA
        BNE LOERR
        CLR >$FF40              ; the motor
        ORCC #$50
        LDA #$35                ; BASIC's low memory: the disk ROM finds its cells there when a game is saved
        STA >$FFA2
        LDX #0
        LDY #$4000
LO3     LDD ,X++
        STD ,Y++
        CMPX #$2000
        BNE LO3
        LDA #$36                ; and the page of its interrupt entries
        STA >$FFA2
        LDX #$FE00
        LDY #$4E00
LO4     LDD ,X++
        STD ,Y++
        CMPX #$FF00
        BNE LO4
        LDX #STAGE2
        LDY #$0E00
LO5     LDA ,X+
        STA ,Y+
        CMPX #STAGEND
        BNE LO5
        JMP $0E00
LOERR   CLR >$FF40              ; back to BASIC
        LDA #$3A
        STA >$FFA2
        ANDCC #$AF
        RTS

OUTSEC  LDD BUFP
        ADDD #256
        CMPD #$6000
        BNE OS1
        INC BLOCK
        LDA BLOCK
        STA >$FFA2
        LDD #$4000
OS1     STD BUFP
        RTS

STAGE2  EQU *
        LDS #$0E00
        STA >$FFD9              ; 1.79 MHz
        INCLUDE "quiet.asm"
        LDX #$FFA0
        LDA #$38
ST1     STA ,X+
        INCA
        CMPA #$40
        BNE ST1
        CLR >$FF91
        LDA #$48                ; memory map on, page $FE00 constant
        STA >$FF90
        STA >$FFDF              ; RAM everywhere
        LDX #0                  ; BASIC must not take this memory for its own after a RESET: with zeros here it starts afresh (measured)
ST1A    CLR ,X+
        CMPX #$0D00
        BNE ST1A
        LDX #$4000              ; the table, which its own copies must not hide: to $0F00
        LDA #$30
        STA >$FFA2
        LDY #$0F00
ST2     LDA ,X+
        STA ,Y+
        CMPY #$1000
        BNE ST2
        LDX #$0F00
ST3     LDA ,X
        CMPA #$FF
        BEQ ST5
        STA >$FFA2
        LDU 1,X
        LDA 3,X
        STA >$FFA1
        LDY 4,X
        LDD 6,X
        LEAX 8,X
        PSHS X
        LEAX D,Y                ; the end
        PSHS X
ST4     LDA ,U+
        STA ,Y+
        CMPY ,S
        BNE ST4
        LEAS 2,S
        PULS X
        BRA ST3
ST5     LDA #$39
        STA >$FFA1
        INCA
        STA >$FFA2
        LDY #$D15C              ; there is a disk
        JMP $E000
STAGEND EQU *

FNAME   FCC "FRANZ09 DAT"
BLOCK   RMB 1
        INCLUDE "files.asm"
LOADEND EQU *
        ORG $3D00
DBUF    RMB 256
FATBUF  RMB 256
