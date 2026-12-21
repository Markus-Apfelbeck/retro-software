; machine.asm: block moves, the clock, the screen and the sound, counted for the MC6809 and the HD6309
; (engine.asm says how). TFM's 3 clocks a byte are written as BRN * (3 clocks) with a factor.
        INCLUDE "defs.asm"
SCREEN  EQU $8000
DIVISOR EQU SEEPT
HALF    EQU $40
DAC     EQU $FF20
VOFF    EQU $FF9D
TASK    EQU $FF91
        ORG $4000

; ==== fill 256 bytes ==================================================================================================
        CPU 6809
;@ 09 fill 256 bytes: STD ,X++ in a loop
        LDX #SCREEN
        CLRA
        CLRB
;@ x64
F1      STD ,X++
        STD ,X++
        CMPX #SCREEN+256
        BNE F1
;@ end
;@ 09 fill 256 bytes: PSHU, 32 bytes a turn
        LDU #SCREEN+256
        LDX #0
        LDY #0
        CLRA
        CLRB
;@ x8
F2      PSHU D,X,Y
        PSHU D,X,Y
        PSHU D,X,Y
        PSHU D,X,Y
        PSHU D,X,Y
        PSHU D
        CMPU #SCREEN
        BNE F2
;@ end
        CPU 6309
;@ 63 fill 256 bytes: TFM r,r+
        LDX #SCREEN
        LDY #SCREEN+1
        LDW #255
        CLR ,X
        TFM X+,Y+
;@ x255
        BRN *
;@ end
;@ 63 fill 256 bytes: PSHU, 32 bytes a turn, W too
        LDU #SCREEN+256
        LDX #0
        LEAY ,X
        CLRD
        CLRW
;@ x8
F3      PSHU D,X,Y
        PSHU D,X,Y
        PSHU D,X,Y
        PSHU D,X,Y
        PSHU D,X,Y
        PSHU D
        CMPU #SCREEN
        BNE F3
;@ end

; ==== copy 256 bytes ==================================================================================================
        CPU 6809
;@ 09 copy 256 bytes: LDD ,X++ STD ,Y++
        LDX #$1000
        LDY #SCREEN
;@ x64
C1      LDD ,X++
        STD ,Y++
        LDD ,X++
        STD ,Y++
        CMPX #$1100
        BNE C1
;@ end
        CPU 6309
;@ 63 copy 256 bytes: TFM
        LDX #$1000
        LDY #SCREEN
        LDW #256
        TFM X+,Y+
;@ x256
        BRN *
;@ end
; A principal variation of eight moves from the child's row to the parent's.
        CPU 6809
;@ 09 copy a line of 8 moves (16 bytes)
        LDU #$1000
        LDY #$1100
;@ x8
C2      LDD ,U++
        STD ,Y++
;@ end
        CPU 6309
;@ 63 copy a line of 8 moves (16 bytes): TFM
        LDX #$1000
        LDY #$1100
        LDW #16
        TFM X+,Y+
;@ x16
        BRN *
;@ end

; ==== one square of the board picture: 20 rows of 10 bytes (320 x 192, 16 colours) ====================================
        CPU 6809
;@ 09 draw a square of 10 x 20 bytes
        LDX #$1000
        LDU #SCREEN
        LDB #20
;@ x20
D1      PSHS B
        LDD ,X++
        STD ,U
        LDD ,X++
        STD 2,U
        LDD ,X++
        STD 4,U
        LDD ,X++
        STD 6,U
        LDD ,X++
        STD 8,U
        LEAU 160,U
        PULS B
        DECB
        BNE D1
;@ end
        CPU 6309
;@ 63 draw a square of 10 x 20 bytes: TFM
        LDX #$1000
        LDY #SCREEN
        LDA #20
;@ x20
D2      LDW #10
        TFM X+,Y+
        LEAY 150,Y
        DECA
        BNE D2
;@ x200
        BRN *
;@ end

; ==== time for a move: clock / moves to go + increment ================================================================
        CPU 6809
; 32 by 16 bits, by shift and subtract: 16 turns.
;@ 09 divide 32 by 16 bits
        LDX #16
;@ x16
T1      LSL <SAVE+3
        ROL <SAVE+2
        ROLB
        ROLA
        BCS T2
        CMPD <DIVISOR
        BLO T3
T2      SUBD <DIVISOR
        INC <SAVE+3
T3      LEAX -1,X
        BNE T1
;@ end
;@ 09 two decimal digits of B
        CLRA
;@ x5
T4      INCA
        SUBB #10
        BCC T4
;@ x1
        DECA
        ADDB #10
;@ end
        CPU 6309
;@ 63 divide 32 by 16 bits: DIVQ (range checked)
        LDQ <SAVE
        CMPD <HALF              ; the quotient fits 15 bits if the dividend's high word is below half the divisor
        BHS *
        DIVQ <DIVISOR
;@ end
;@ 63 two decimal digits of B: DIVD (B below 100)
        CLRA
        DIVD #10                ; at most 9: no overflow
;@ end

; ==== the memory map ==================================================================================================
        CPU 6809
;@ 09 change all eight windows, one by one
        LDX #$FFA0
        LDU #$1000
;@ x4
        LDD ,U++
        STD ,X++
;@ end
;@ 09 change all eight windows by the task register
        LDA #1
        STA >TASK
;@ end
        CPU 6309
;@ 63 change all eight windows by the task register
        LDA #1
        STA >TASK
;@ end

; ==== scrolling 80 columns by 23 rows, characters and attributes: 3,680 bytes =========================================
        CPU 6809
;@ 09 scroll the text by copying
        LDX #SCREEN+160
        LDU #SCREEN
;@ x920
S1      LDD ,X++
        STD ,U++
        LDD ,X++
        STD ,U++
        CMPX #SCREEN+3840
        BNE S1
;@ end
        CPU 6309
;@ 63 scroll the text by TFM
        LDX #SCREEN+160
        LDY #SCREEN
        LDW #3680
        TFM X+,Y+
;@ x3680
        BRN *
;@ end
        CPU 6809
;@ 09 scroll by the display's start address
        LDD <SAVE
        ADDD #20
        STD <SAVE
        STD >VOFF
;@ end

; ==== interrupts ======================================================================================================
; The clock's tick: the entry's stacking is not an instruction and stands in DESIGN.md.
        CPU 6809
;@ 09 clock tick, body
        LDA >$FF92
        INC >$FE40
        BNE T9
        INC >$FE41
T9      RTI
;@ end
        CPU 6309
;@ 63 clock tick, body
        LDA >$FF92
        INC >$FE40
        BNE T8
        INC >$FE41
T8      RTI
;@ end
        CPU 6809
;@ 09 sound sample in the fast interrupt, body
        PSHS A
        LDA >$FF93
        LDA $1000
        STA >DAC
        INC *-3
        PULS A
;@ end
        CPU 6309
;@ 63 sound sample in the fast interrupt, body
        PSHS A
        LDA >$FF93
        LDA $1000
        STA >DAC
        INC *-3
        PULS A
;@ end
