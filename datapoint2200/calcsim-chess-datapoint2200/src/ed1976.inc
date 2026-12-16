. The 1976 edition runs with interrupts disabled throughout (no clock is used): the interrupt
. guards of io.inc assemble to nothing.
DIX     MACRO
        ENDM
EIX     MACRO
        ENDM
TICKWIN MACRO
        ENDM
WDL     EQU     31              ; the dialogue window's first column (the board: columns 0-29)
