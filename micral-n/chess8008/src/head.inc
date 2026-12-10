        EXTENDED
        CPU     8008
. ================================================================================================
. Macros of the port (each one a Datapoint 2200 idiom for an 8080 instruction the 2200 lacks;
. PORTING.md explains them). A, flags and the registers named are changed as stated.
. ================================================================================================
. LMI n: MVI M,n (the 2200 has no load-immediate into memory, RM Table 4-4: 076 is undefined); A = n
LMI     MACRO   n
        LA      \n
        LMA
        ENDM
. CELL x: H:L = the address x (LXI H,x)
CELL    MACRO   x
        LH      HI(\x)
        LL      LO(\x)
        ENDM
. LDAX_ x: LDA x (A = the byte at x; H:L = x)
LDA_    MACRO   x
        LH      HI(\x)
        LL      LO(\x)
        LAM
        ENDM
. STA_ x: STA x (the byte at x = A; H:L = x)
STA_    MACRO   x
        LH      HI(\x)
        LL      LO(\x)
        LMA
        ENDM
. PSHA: PUSH PSW for A alone (A through the mailbox MBOX onto the soft stack; H:L changed)
PSHA    MACRO
        LH      HI(MBOX)
        LL      LO(MBOX)
        LMA
        CALL    SPSHM
        ENDM
. POPA: POP PSW for A alone (A from the soft stack; H:L changed, flags kept)
POPA    MACRO
        CALL    SPOPM
        LH      HI(MBOX)
        LL      LO(MBOX)
        LAM
        ENDM
