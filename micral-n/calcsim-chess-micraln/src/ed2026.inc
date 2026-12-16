. The 2026 edition keeps a clock: on the 2200 a 1 ms interrupt; on the Micral N the clock is
. counted (NODEC adds a node's machine time to TIMER) and runs for real only while KEYIN waits
. (micral.inc). The interrupt guards of the 2200's console assemble to nothing.
DIX     MACRO
        ENDM
EIX     MACRO
        ENDM
. LHLD_ x: LHLD x (H:L = the word at x; x and x+1 on one page); A = the low byte
LHLD_   MACRO   x
        LH      HI(\x)
        LL      LO(\x)
        LAM
        LL      LO(\x)+1
        LHM
        LLA
        ENDM
. SHLD_ x,r: SHLD x through A and register r (H:L = x+1 afterwards, A = the old L, r = the old H)
SHLD_   MACRO   x,r
        LAL
        L\{r}H
        LH      HI(\x)
        LL      LO(\x)
        LMA
        LL      LO(\x)+1
        LM\{r}
        ENDM
. SDE_ x: the word in D:E to x (H:L = x+1)
SDE_    MACRO   x
        LH      HI(\x)
        LL      LO(\x)
        LME
        LL      LO(\x)+1
        LMD
        ENDM
. LDE_ x: D:E = the word at x (H:L = x+1)
LDE_    MACRO   x
        LH      HI(\x)
        LL      LO(\x)
        LEM
        LL      LO(\x)+1
        LDM
        ENDM
. XCHG_: exchange D:E and H:L (A changed)
XCHG_   MACRO
        LAH
        LHD
        LDA
        LAL
        LLE
        LEA
        ENDM
. DADD_: DAD D (H:L += D:E, the carry as the 8080's; A changed)
DADD_   MACRO
        LAL
        ADE
        LLA
        LAH
        ACD
        LHA
        ENDM
. INXH_: INX H (A and the flags changed)
INXH_   MACRO
        LAL
        AD      1
        LLA
        LAH
        AC      0
        LHA
        ENDM
. INL_: INX H / INR L within a page (A and the flags changed)
INL_    MACRO
        LAL
        AD      1
        LLA
        ENDM
. DCL_: DCX H / DCR L within a page
DCL_    MACRO
        LAL
        SU      1
        LLA
        ENDM
. INXD_: INX D
INXD_   MACRO
        LAE
        AD      1
        LEA
        LAD
        AC      0
        LDA
        ENDM
. INE_: INX D / INR E within a page
INE_    MACRO
        LAE
        AD      1
        LEA
        ENDM
. INRM_: INR M (the carry changed too, unlike the 8080's)
INRM_   MACRO
        LAM
        AD      1
        LMA
        ENDM
. DCXH_: DCX H (A and the flags changed)
DCXH_   MACRO
        LAL
        SU      1
        LLA
        LAH
        SB      0
        LHA
        ENDM
. DCXD_: DCX D
DCXD_   MACRO
        LAE
        SU      1
        LEA
        LAD
        SB      0
        LDA
        ENDM
WDL     EQU     32              ; the dialogue window's first column (the board with its rank digits
.                               ; and letters: columns 0-30; the dialogue 48 columns)
. The V forms: the same with H already at the cell page (VPG) - no LH. Used only where the straight-line
. code before sets H = VPG (tools/opt/redund.py --check verifies every use at build time).
LDAV    MACRO   x
        ASSERT  HI(\x) = VPG,"LDAV: a cell of VPAGE"
        LL      LO(\x)
        LAM
        ENDM
STAV    MACRO   x
        ASSERT  HI(\x) = VPG,"STAV: a cell of VPAGE"
        LL      LO(\x)
        LMA
        ENDM
LHLDV   MACRO   x
        ASSERT  HI(\x) = VPG,"LHLDV: a cell of VPAGE"
        LL      LO(\x)
        LAM
        LL      LO(\x)+1
        LHM
        LLA
        ENDM
SDEV    MACRO   x
        ASSERT  HI(\x) = VPG,"SDEV: a cell of VPAGE"
        LL      LO(\x)
        LME
        LL      LO(\x)+1
        LMD
        ENDM
LDEV    MACRO   x
        ASSERT  HI(\x) = VPG,"LDEV: a cell of VPAGE"
        LL      LO(\x)
        LEM
        LL      LO(\x)+1
        LDM
        ENDM
