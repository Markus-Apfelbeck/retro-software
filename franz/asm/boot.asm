; boot.asm: the start of the cartridge at $C000. The machine's own ROM jumps here when it finds the cartridge (SM 5, theory of the
; cartridge interrupt). tools/mkcart.py puts a table of copies behind this code: source, its end, block, place in the window.
;
; The program does not run in the ROM: everything is copied to RAM, then the ROMs are switched off. The copying itself runs in low
; RAM, because the cartridge's lower half can only be seen when both halves are.
        CPU 6809
        ORG $C000
        ORCC #$50               ; no interrupts
        STA >$FFD9              ; 1.79 MHz
        LDX #STAGE2
        LDY #$0E00
B1      LDA ,X+
        STA ,Y+
        CMPX #STAGEND
        BNE B1
        JMP $0E00
STAGE2  LDX #$FF01              ; the PIAs ask for nothing: no horizontal, field, serial or cartridge interrupt
        LDA ,X
        ANDA #$FE
        STA ,X
        LDA 2,X
        ANDA #$FE
        STA 2,X
        LDX #$FF21
        LDA ,X
        ANDA #$FE
        STA ,X
        LDA 2,X
        ANDA #$FE
        STA 2,X
        CLR >$FF92              ; nor does the GIME
        CLR >$FF93
        LDX #$FFA0              ; the map of the search (task 0): blocks $38 to $3F
        LDA #$38
B2      STA ,X+
        INCA
        CMPA #$40
        BNE B2
        CLR >$FF91
        LDA #$4B                ; memory map on, page $FE00 constant, 32 KB of cartridge ROM
        STA >$FF90
        LDX #COPIES
B3      LDU ,X                  ; 0 ends the table
        BEQ B5
        LDA 4,X
        STA >$FFA1              ; the block at $2000
        LDY 5,X
B4      LDA ,U+
        STA ,Y+
        CMPU 2,X
        BNE B4
        LEAX 7,X
        BRA B3
B5      LDA #$39
        STA >$FFA1
        STA >$FFDF              ; RAM everywhere
        JMP $E000
STAGEND EQU *
COPIES  EQU *
