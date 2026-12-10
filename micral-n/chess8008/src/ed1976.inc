. The 1976 edition uses no clock: the interrupt guards of the 2200's console assemble to nothing.
DIX     MACRO
        ENDM
EIX     MACRO
        ENDM
TICKWIN MACRO
        ENDM
WDL     EQU     31              ; the dialogue window's first column (the board: columns 0-29)
. [8008] THE SOFT STACK (1976 edition). The 8008 cannot read its return stack, so the 2200's SENTER
. (move the return address to memory) is impossible. A routine of the generator's recursion is
. entered by SCALL, which writes the return address (its own next label) onto the soft stack and
. jumps; SRET reads it back into the jump in RAM (TRAMP) and jumps there. Both use loads only
. (the pointer moves through the tables INCT and DECT), so the flags survive; SCALL changes A,
. H:L; SRET changes B, H:L and keeps A and the flags (SNGMV, LINE return their flags). Two pages,
. SSHI and SSLO, hold the high and low bytes at the index SSP.
SCALL   MACRO   t
        LH      HI(SSP)
        LL      LO(SSP)
        LLM
        LH      SSLO
        LM      LO(@R)
        LH      SSHI
        LM      HI(@R)
        LH      INCTPG
        LAM
        LH      HI(SSP)
        LL      LO(SSP)
        LMA
        JMP     \t
@R
        ENDM
. SCFZ t: CFZ t as a soft call
SCFZ    MACRO   t
        JTZ     @N
        SCALL   \t
@N
        ENDM
. PSHA / POPA: PUSH PSW / POP PSW for A alone (onto SSLO at SSP; H:L changed, A changed by PSHA)
PSHA    MACRO
        LH      HI(SSP)
        LL      LO(SSP)
        LLM
        LH      SSLO
        LMA
        LH      INCTPG
        LAM
        LH      HI(SSP)
        LL      LO(SSP)
        LMA
        ENDM
POPA    MACRO
        LH      HI(SSP)
        LL      LO(SSP)
        LLM
        LH      DECTPG
        LAM
        LH      HI(SSP)
        LL      LO(SSP)
        LMA
        LLA
        LH      SSLO
        LAM
        ENDM
