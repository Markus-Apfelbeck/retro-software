.================================================================================================
. THE ENGINE (2026). Board: 0x88 mailbox (BRD) plus a piece list (PLIST) with absolute colours;
. the side to move is STM. Piece codes: P1 N2 K3 B5 R6 Q7, +8 black.
.================================================================================================
.*** ATTKD: is square A attacked by colour ATBY? NZ (A=1) yes, Z (A=0) no ***
. [2200] the 8080's table pointer D:E is E on the table page; AKDIR is register D.
CHKME   LH      VPG
        LL      LO(STM)
        LAM
        ADA
        LLA                     ; (PLIST at offset 0)
        LCM
        LL      LO(STM)
        LAM
        XR      8
        LL      LO(ATBY)
        LMA
        LAC
        JMP     ATTKD
. ATTOPP: is square A attacked by the side not to move? ATBY becomes the opponent of STM, then ATTKD.
. GCAST asks it for the king's square and the squares the king crosses (FIDE Laws of Chess, 3.8.2).
ATTOPP  LCA
        LDA_    STM
        XR      8
        LL      LO(ATBY)
        LMA
        LAC
ATTKD   LCA
        LH      VPG
        LL      LO(ATBY)
        LAM
        OR      1
        LBA
        ND      8
        LAC
        JTZ     AKW
        AD      0FH
        JMP     AK0
AKW     SU      11H
AK0     LH      BRDH
        LLA
        ND      88H
        JFZ     AK1
        LAM
        CPB
        JTZ     AKYES
AK1     LAL
        AD      2
        LLA
        ND      88H
        JFZ     AK2
        LAM
        CPB
        JTZ     AKYES
AK2     LH      VPG
        LL      LO(ATBY)
        LAM
        OR      2
        LBA
        LE      LO(KNOFF)
        CALL    AKSTEP
        RFZ
        LH      VPG             ;[2200] speed pass 2: the king by one look-up, not 8 steps: its square
        LL      LO(ATBY)        ; K (piece list slot 0) is next to C if DIRT[K-C+77H] = K-C
        LAM
        ADA
        LLA
        LH      PLISTH
        LAM
        SUC
        JTZ     AKNK            ; (K = C: not an attack, as the steps never look at C)
        LBA
        AD      77H
        LLA
        LH      DIRTH
        LAM
        CPB
        JTZ     AKYES
AKNK
        LH      VPG
        LL      LO(ATBY)
        LAM
        OR      6
        LBA
        LE      LO(DIRS)        ;[2200] speed pass 2: the ray loops end on E, not on a counter cell
AK3     LH      TABPG
        LLE
        LDM                     ; D: the direction (AKDIR)
        LH      BRDH
        LLC
AK4     LAL
        ADD
        LLA
        ND      88H
        JFZ     AK5
        LAM
        ORA
        JTZ     AK4
        ND      0EH
        CPB
        JTZ     AKYES
AK5     LAE
        AD      1
        LEA
        CP      LO(DIRS)+4
        JFZ     AK3
        LH      VPG
        LL      LO(ATBY)
        LAM
        OR      5
        LBA
AK6     LH      TABPG
        LLE
        LDM
        LH      BRDH
        LLC
AK7     LAL
        ADD
        LLA
        ND      88H
        JFZ     AK8
        LAM
        ORA
        JTZ     AK7
        ND      0DH
        CPB
        JTZ     AKYES
AK8     LAE
        AD      1
        LEA
        CP      LO(DIRS)+8
        JFZ     AK6
        XRA
        RET
AKSTEP  LH      TABPG           ; LDAX D / ORA A / RZ / INX D
        LLE
        LAE
        AD      1
        LEA
        LAM
        ORA
        RTZ
        ADC
        LLA
        ND      88H
        JFZ     AKSTEP
        LH      BRDH
        LAM
        CPB
        JFZ     AKSTEP
AKYES   LA      1
        ORA
        RET
.*** ILLEG: after MAKE, NZ if the mover's king is attacked (2026 shortcut along one line) ***
ILLEG   LH      VPG
        LL      LO(STM)
        LAM
        LL      LO(ATBY)
        LMA
        XR      8
        ADA
        LLA
        LCM
        LL      LO(MFLAG)
        LAM
        ORA
        JTS     ILFULL
        LL      LO(MPC)
        LAM
        ND      7
        CP      3
        JTZ     ILFULL
        LL      LO(INCHK)
        LAM
        ND      1
        JFZ     ILFULL
        LL      LO(MFROM)
        LAM
        SUC
        AD      77H
        LLA
        LH      DIRTH
        LAM
        ORA
        RTZ
        LDA
        LH      BRDH
        LLC
IL1     LAL
        ADD
        LLA
        ND      88H
        JFZ     ILOK
        LAM
        ORA
        JTZ     IL1
        LEA
        LAD
        CP      1
        JTZ     ILORTH
        CP      0FFH
        JTZ     ILORTH
        CP      10H
        JTZ     ILORTH
        CP      0F0H
        JTZ     ILORTH
        LDA_    ATBY
        OR      5
        LBA
        LAE
        ND      0DH
        JMP     ILCMP
ILORTH  LDA_    ATBY
        OR      6
        LBA
        LAE
        ND      0EH
ILCMP   CPB
        JTZ     AKYES
ILOK    XRA
        RET
ILFULL  LAC
        JMP     ATTKD
.*** GEN: pseudo-legal moves of STM at MVPUT ***
. entry: from, to, flag, order score. Flag: promotion piece (bits 0-2), 20H double step,
. 40H castling, 80H en passant. CAPONL=1: captures and queening.
GEN     LDA_    STM
        ADA
        LCA
GEN1    LH      PLISTH
        LLC
        LAM
        CP      0CCH
        JTZ     GENX
        LL      LO(GFROM)
        LMA
        LLA
        LH      BRDH
        LAM
        LH      VPG
        LL      LO(GCODE)
        LMA
        LL      LO(GSLOT)       ; PUSH B (the generators do not recurse: a cell)
        LMC
        ND      7
        SU      1
        ADA
        AD      LO(GTAB)
        LLA
        LH      TABPG
        LEM                     ;[8008] the generator's address into GEN's jump in RAM (TRAMP:
        INL                     ; JMP lo hi); the 8008 has no jump through a register
        LDM
        LH      VPG
        LL      LO(TRAMP)+1
        LME
        INL
        LMD
        CALL    TRAMP           ; LXI D,GENRET / PUSH D / PCHL
GENRET  LDA_    GSLOT           ; POP B
        LCA
GENX    LAC
        AD      1
        LCA
        ND      0FH
        JFZ     GEN1
        RET
GBIS    LE      LO(DIRS)+4
        LC      4
        JMP     SLIDE
GROOK   LE      LO(DIRS)
        LC      4
        JMP     SLIDE
GQUEEN  LE      LO(DIRS)
        LC      8
SLIDE
SL1     LH      TABPG           ; [2200] the direction in D
        LLE
        LDM
        LH      VPG
        LL      LO(GFROM)
        LBM
        LL      LO(CAPONL)      ; [2200] speed pass 2: CAPONL read once a ray, two inner loops; H stays
        LAM                     ; BRDH in them (ADDMV returns with it)
        ORA
        LH      BRDH
        JFZ     SLC
SL2     LAB
        ADD
        LBA
        ND      88H
        JFZ     SL4
        LLB
        LAM
        ORA
        JFZ     SL3
        CALL    ADD0
        JMP     SL2
SLC     LAB                     ; captures only: past the empty squares
        ADD
        LBA
        ND      88H
        JFZ     SL4
        LLB
        LAM
        ORA
        JTZ     SLC
SL3     LH      VPG
        LL      LO(GCODE)
        XRM
        ND      8
        CFZ     ADD0
SL4     INE_
        LAC
        SU      1
        LCA
        JFZ     SL1
        RET
GKNI    LE      LO(KNOFF)
        LC      LO(KNOFF)+8     ;[2200] speed pass 2: C = the table's end, D = the from-square
        JMP     STEP
GKING   LE      LO(DIRS)
        LC      LO(DIRS)+8
        CALL    STEP
        JMP     GCAST
. STEP: the one-step pieces, knight and king: each offset of the table from E up to C, added to GFROM.
. An empty target is a move (not when CAPONL asks for captures only), an enemy piece a capture (ADD0).
STEP    LDA_    GFROM
        LDA
ST1     LH      TABPG
        LLE
        LAM
        ADD
        LBA
        ND      88H
        JFZ     ST3
        LH      BRDH
        LLB
        LAM
        ORA
        JTZ     ST2
        LH      VPG
        LL      LO(GCODE)
        XRM
        ND      8
        CFZ     ADD0
        JMP     ST3
ST2     LDA_    CAPONL
        ORA
        CTZ     ADD0
ST3     LAE
        AD      1
        LEA
        CPC
        JFZ     ST1
        RET
. castling: rights, empty squares, rook at home, the king not in check and not crossing an
. attacked square
GCAST   LDA_    CAPONL
        ORA
        RFZ
        LL      LO(STM)
        LAM
        ORA
        LL      LO(CASTL)
        LAM
        LB      0
        JTZ     GC1
        SRC
        SRC
        LB      70H
GC1     ND      3
        RTZ
        LL      LO(GCRT)
        LMA
        LAB
        LL      LO(GCBS)
        LMA
        AD      4
        CALL    ATTOPP
        RFZ
        LDA_    GCRT
        SRC
        JFC     GC4
        LL      LO(STM)
        LAM
        OR      6
        LBA                     ; B: the own rook
        LL      LO(GCBS)
        LAM
        AD      5
        LLA
        LH      BRDH
        LCM
        INL_
        LAC
        ORM
        JFZ     GC4
        INL_
        LAB
        CPM
        JFZ     GC4
        LDA_    GCBS
        AD      5
        CALL    ATTOPP
        JFZ     GC4
        LDA_    GCBS
        AD      6
        LBA
        LA      40H
        CALL    ADDMV
GC4     LDA_    GCRT
        ND      2
        RTZ
        LL      LO(GCBS)
        LAM
        AD      1
        LLA
        LH      BRDH
        LCM
        INL_
        LAC
        ORM
        LCA
        INL_
        LAC
        ORM
        RFZ
        LH      VPG
        LL      LO(STM)
        LAM
        OR      6
        LBA
        LL      LO(GCBS)
        LLM
        LH      BRDH
        LAB
        CPM
        RFZ
        LDA_    GCBS
        AD      3
        CALL    ATTOPP
        RFZ
        LDA_    GCBS
        AD      2
        LBA
        LA      40H
        JMP     ADDMV
GPAWN   LDA_    STM
        ORA
        LC      10H
        JTZ     GP0
        LC      0F0H
GP0     LDA_    GFROM
        ADC
        SU      1
        CALL    GPCAP
        LDA_    GFROM
        ADC
        AD      1
        CALL    GPCAP
        LDA_    GFROM
        ADC
        LBA
        LH      BRDH
        LLA
        LAM
        ORA
        RFZ
        CALL    PROMRK
        JTZ     GPPRO
        LDA_    CAPONL
        ORA
        RFZ
        CALL    ADD0
        LDA_    STM
        ORA
        LE      10H
        JTZ     GP1
        LE      60H
GP1     LL      LO(GFROM)
        LAM
        ND      0F0H
        CPE
        RFZ
        LAB
        ADC
        LBA
        LH      BRDH
        LLA
        LAM
        ORA
        RFZ
        LA      20H
        JMP     ADDMV
. GPCAP: a pawn's diagonal step to square A: an enemy piece there is a capture, on the last rank with the four
. promotions (GPPRO); the en passant square EPSQ gives the en passant capture (flag 80H); else nothing.
GPCAP   LBA
        ND      88H
        RFZ
        LH      BRDH
        LLB
        LAM
        ORA
        JTZ     GPEP
        LH      VPG
        LL      LO(GCODE)
        XRM
        ND      8
        RTZ
        CALL    PROMRK
        JTZ     GPPRO
        JMP     ADD0
GPEP    LDA_    EPSQ
        CPB
        RFZ
        LA      80H
        JMP     ADDMV
GPPRO   LA      7
        CALL    ADDMV
        LDA_    CAPONL
        ORA
        RFZ
        LA      6
        CALL    ADDMV
        LA      5
        CALL    ADDMV
        LA      2
        JMP     ADDMV
. PROMRK: Z if square B is on the last rank of the side to move (rank 8 for White, rank 1 for Black).
PROMRK  LDA_    STM
        ORA
        LAB
        JFZ     PRB
        ND      0F0H
        CP      70H
        RET
PRB     ND      0F0H
        RET
.*** ADDMV: store GFROM->B, flag A, with its order score (2026 move ordering): captures
. 40H+8*victim-attacker (MVV-LVA), killers 38H/37H, queening +60H, under-promotions 1, other
. moves 0. [2200] C, D, E kept through cells (the 8080 kept D:E on the stack, C untouched).
ADD0    XRA
. ADDMV: the entry with the flag in A (ADD0 above: flag 0, a plain move).
ADDMV   LH      VPG
        LL      LO(SVC)
        LMC
        LL      LO(SVD)
        LMD
        LL      LO(SVE)
        LME
        LDA                     ; D: the flag
        LH      BRDH
        LLB
        LAM
        ND      7
        LEA                     ; E: the victim
        LAD
        ORA
        JFS     AM1
        LE      1
AM1     LAE
        ORA
        JTZ     AMQ
        ADA
        ADA
        ADA
        AD      40H
        LEA
        LDA_    GCODE
        ND      7
        LLA
        LAE
        SUL
        JMP     AMP
AMQ     LDA_    GFROM
        LEA                     ; (the 8080's L)
        LL      LO(KIL1)
        LAM
        CPE
        JFZ     AMK2
        LL      LO(KIL1)+1
        LAM
        CPB
        LA      38H
        JTZ     AMP
AMK2    LL      LO(KIL2)
        LAM
        CPE
        LA      0
        JFZ     AMP
        LL      LO(KIL2)+1
        LAM
        CPB
        LA      0
        JFZ     AMP
        LA      37H
AMP     LEA
        LAD
        ND      7
        JTZ     AMS
        CP      7
        JTZ     AMPQ
        LE      1
        JMP     AMS
AMPQ    LAE
        AD      60H
        LEA
AMS     LH      VPG             ; the entry: from, to, flag, score (4-byte entries never cross a page)
        LL      LO(GFROM)
        LCM
        LL      LO(MVPUT)
        LAM
        LL      LO(MVPUT)+1
        LHM
        LLA                     ; [2200] speed pass 2: A keeps L, so L + 1 is AD 1 / LLA
        LMC
        AD      1
        LLA
        LMB
        AD      1
        LLA
        LMD
        AD      1
        LLA
        LME
        AD      1               ; MVPUT + 4 (the carry survives the loads)
        LH      VPG
        LL      LO(MVPUT)
        LMA
        LL      LO(MVPUT)+1
        LAM
        AC      0
        LMA
        LL      LO(SVC)
        LCM
        LL      LO(SVD)
        LDM
        LL      LO(SVE)
        LEM
        LH      BRDH
        RET
.*** MAKE: play move (HL); 16-byte undo record ***
. The score is kept up to date as the move is made (2026 incremental evaluation).
. Record: MFROM MTO MFLAG MPC MSLOT MCAP MCSL MCSQ CASTL EPSQ HMC SCORE(2) (as the 8080's PUSHes).
MAKE    LBM                     ; (a game record's entry may cross a page: INX H in 16 bits)
        INXH_
        LCM
        INXH_
        LDM
        LH      VPG
        LL      LO(MFROM)
        LMB
        LL      LO(MTO)
        LMC
        LL      LO(MFLAG)
        LMD
        LH      BRDH
        LLB
        LAM
        LH      VPG
        LL      LO(MPC)
        LMA
        LH      BRDH
        LAB
        AD      8
        LLA
        LAM
        LH      VPG
        LL      LO(MSLOT)
        LMA
        LAD
        ORA
        LAC
        JFS     MK1
        ND      0FH
        LEA
        LAB
        ND      0F0H
        ORE
MK1     LL      LO(MCSQ)
        LMA
        LEA
        LH      BRDH
        LLE
        LAM
        LH      VPG
        LL      LO(MCAP)
        LMA
        ORA
        JTZ     MK2
        LAE
        AD      8
        LLA
        LH      BRDH
        LAM
        LH      VPG
        LL      LO(MCSL)
        LMA
MK2     LL      LO(UNDOP)       ; the undo record (the 8080 wrote it with PUSH)
        LEM
        LL      LO(MFROM)
        LBM
        LL      LO(MTO)
        LCM
        LL      LO(MFLAG)
        LDM
        LL      LO(UNDOP)+1
        LHM
        LAE                     ;[2200] speed pass 2: A keeps L in the undo record's writes
        LLA
        LMB
        AD      1
        LLA
        LMC
        AD      1
        LLA
        LMD
        LH      VPG
        LL      LO(MPC)
        LBM
        LL      LO(MSLOT)
        LCM
        LL      LO(MCAP)
        LDM
        LL      LO(UNDOP)+1
        LHM
        LAE
        AD      3
        LLA
        LMB
        AD      1
        LLA
        LMC
        AD      1
        LLA
        LMD
        LH      VPG
        LL      LO(MCSL)
        LBM
        LL      LO(MCSQ)
        LCM
        LL      LO(CASTL)
        LDM
        LL      LO(UNDOP)+1
        LHM
        LAE
        AD      6
        LLA
        LMB
        AD      1
        LLA
        LMC
        AD      1
        LLA
        LMD
        LH      VPG
        LL      LO(EPSQ)
        LBM
        LL      LO(HMC)
        LCM
        LL      LO(SCORE)
        LDM
        LL      LO(UNDOP)+1
        LHM
        LAE
        AD      9
        LLA
        LMB
        AD      1
        LLA
        LMC
        AD      1
        LLA
        LMD
        LH      VPG
        LL      LO(SCORE)+1
        LBM
        LL      LO(UNDOP)+1
        LHM
        LAE
        AD      12
        LLA
        LMB
        LH      VPG             ; UNDOP + 16
        LL      LO(UNDOP)
        LAE
        AD      16
        LMA
        LL      LO(UNDOP)+1
        LAM
        AC      0
        LMA
        LL      LO(MCAP)
        LAM
        ORA
        JTZ     MK3
        LL      LO(MCSL)
        LAM
        LLA                     ; (PLIST at offset 0)
        LMI     0CCH
        LL      LO(MCSQ)
        LBM
        LH      BRDH
        LLB
        LMI     0
        LDA_    MCAP
        CALL    SCSUB
        XRA
        STA_    HMC
        JMP     MK4
MK3     LDA_    MPC
        ND      7
        CP      1
        LL      LO(HMC)
        JTZ     MK3P
        INRM_
        JMP     MK4
MK3P    LMI     0
MK4     LDA_    MFROM
        LBA
        LL      LO(MPC)
        LAM
        CALL    SCSUB
        LDA_    MFROM
        LH      BRDH
        LLA
        LMI     0
        LDA_    MFLAG
        ND      7
        JTZ     MK5
        LBA
        LL      LO(MPC)
        LAM
        ND      8
        ORB
        JMP     MK6
MK5     LDA_    MPC
MK6     LDA                     ; D: the piece on the new square
        LH      VPG
        LL      LO(MSLOT)
        LCM
        LL      LO(MTO)
        LBM
        LH      BRDH
        LLB
        LMD
        LAB
        AD      8
        LLA
        LMC
        LH      PLISTH
        LLC
        LMB
        LAD
        CALL    SCADD
        LDA_    MFLAG
        ND      40H
        JTZ     MK8
        LL      LO(MTO)
        LAM
        LCA
        ND      0FH
        CP      6
        LAC
        JFZ     MK7
        AD      1
        LBA
        LAC
        SU      1
        LCA
        JMP     MKR
MK7     SU      2
        LBA
        LAC
        AD      1
        LCA
MKR     CALL    MOVPC
        LAD
        STA_    MTMP
        CALL    SCSUB
        LDA_    MTMP
        LBC
        CALL    SCADD
MK8     LA      0CCH
        STA_    EPSQ
        LL      LO(MFLAG)
        LAM
        ND      20H
        JTZ     MK9
        LL      LO(MFROM)
        LBM
        LL      LO(MTO)
        LAM
        ADB
        SRC                     ; RAR after the sum (no carry): a shift right
        ND      07FH
        LL      LO(EPSQ)
        LMA
MK9     LDA_    CASTL
        ORA
        JTZ     MK11
        LL      LO(MFROM)       ;only moves from or to the first or last rank matter
        LAM
        ND      70H
        JTZ     MK9A
        CP      70H
        JTZ     MK9A
        LL      LO(MTO)
        LAM
        ND      70H
        JTZ     MK9A
        CP      70H
        JFZ     MK11
MK9A    LE      LO(CRTAB)
MK10    LH      TABPG
        LLE
        LAM
        CP      0FFH
        JTZ     MK11
        LBA
        INE_
        LDA_    MFROM
        CPB
        JTZ     MKC
        LL      LO(MTO)
        LAM
        CPB
        JFZ     MKN
MKC     LH      TABPG
        LLE
        LAM
        LH      VPG
        LL      LO(CASTL)
        NDM
        LMA
MKN     INE_
        JMP     MK10
MK11    LDA_    STM
        XR      8
        LMA
        RET
.*** UNMAKE: take back the last MAKE ***
UNMAKE  LH      VPG             ; UNDOP - 16
        LL      LO(UNDOP)
        LAM
        SU      16
        LMA
        LEA
        LL      LO(UNDOP)+1
        LAM
        SB      0
        LMA
        LHA
        LAE                     ;[2200] speed pass 2: A keeps L in the undo record's reads
        LLA
        LBM
        AD      1
        LLA
        LCM
        AD      1
        LLA
        LDM
        LH      VPG
        LL      LO(MFROM)
        LMB
        LL      LO(MTO)
        LMC
        LL      LO(MFLAG)
        LMD
        LL      LO(UNDOP)+1
        LHM
        LAE
        AD      3
        LLA
        LBM
        AD      1
        LLA
        LCM
        AD      1
        LLA
        LDM
        LH      VPG
        LL      LO(MPC)
        LMB
        LL      LO(MSLOT)
        LMC
        LL      LO(MCAP)
        LMD
        LL      LO(UNDOP)+1
        LHM
        LAE
        AD      6
        LLA
        LBM
        AD      1
        LLA
        LCM
        AD      1
        LLA
        LDM
        LH      VPG
        LL      LO(MCSL)
        LMB
        LL      LO(MCSQ)
        LMC
        LL      LO(CASTL)
        LMD
        LL      LO(UNDOP)+1
        LHM
        LAE
        AD      9
        LLA
        LBM
        AD      1
        LLA
        LCM
        AD      1
        LLA
        LDM
        AD      1
        LLA
        LAM
        LH      VPG
        LL      LO(EPSQ)
        LMB
        LL      LO(HMC)
        LMC
        LL      LO(SCORE)
        LMD
        LL      LO(SCORE)+1
        LMA
        LL      LO(MTO)
        LLM
        LH      BRDH
        LMI     0
        LDA_    MPC
        LBA
        LL      LO(MSLOT)
        LCM
        LL      LO(MFROM)
        LDM
        LH      BRDH
        LLD
        LMB
        LAL
        AD      8
        LLA
        LMC
        LH      PLISTH
        LLC
        LMD
        LDAV    MCAP
        ORA
        JTZ     UM1
        LBA
        LL      LO(MCSL)
        LCM
        LL      LO(MCSQ)
        LDM
        LH      BRDH
        LLD
        LMB
        LAL
        AD      8
        LLA
        LMC
        LH      PLISTH
        LLC
        LMD
UM1     LDA_    MFLAG
        ND      40H
        CFZ     UNCAST
        LDA_    STM
        XR      8
        LMA
        RET
UNCAST  LDA_    MTO
        LBA
        ND      0FH
        CP      6
        LAB
        JFZ     UCQ
        SU      1
        LBA
        AD      2
        LCA
        JMP     MOVPC
UCQ     AD      1
        LBA
        SU      3
        LCA
. MOVPC: piece on B to empty C; D = piece, E = slot
MOVPC   LH      BRDH
        LLB
        LDM
        LMI     0
        LAL
        AD      8
        LLA
        LEM
        LLC
        LMD
        LAL
        AD      8
        LLA
        LME
        LLE
        LH      PLISTH
        LMC
        RET
.*** evaluation (2026): material + piece-square tables, kept in SCORE by MAKE; the kings'
. tables (middle game or end game) are added by EVAL.
. PSQV: value of piece A on square B, owner's view -> D:E (B, C kept)
PSQV    LDA
        ND      7
        CP      3
        JTZ     PSQK
        ADA
        ADA
        AD      LO(PSTIX)
        LH      VPG
        LL      LO(PSIX)
        LMA
        LH      TABPG
        LLA
        LAD
        ND      8
        LAB
        JTZ     PSQ1
        XR      70H
PSQ1    ADM
        LEA
        INL_
        LHM                     ; the table's page
        LLE
        LEM                     ; E: the table's value (signed)
        LH      VPG
        LL      LO(PSIX)
        LAM
        AD      3
        LH      TABPG
        LLA
        LDM                     ; D: the material, high byte
        DCL_
        LAE
        ADM                     ; + its low byte
        LHE                     ; (the value's sign kept in H)
        LEA
        LAD
        AC      0
        LDA
        LAH
        ORA
        RFS
        LAD
        SU      1
        LDA
        RET
PSQK    LD      0
        LE      0
        RET
SCADD   LH      VPG             ; PUSH PSW / POP PSW: the piece in a cell
        LL      LO(SCPC)
        LMA
        CALL    PSQV
        LH      VPG
        LL      LO(SCPC)
        LAM
        ND      8
        JTZ     SCPLUS
SCMIN   LL      LO(SCORE)
        LAM
        SUE
        LMA
        LL      LO(SCORE)+1
        LAM
        SBD
        LMA
        RET
SCPLUS  LL      LO(SCORE)
        LAM
        ADE
        LMA
        LL      LO(SCORE)+1
        LAM
        ACD
        LMA
        RET
. SCSUB: take piece A's piece-square value on its square (PSQV) out of SCORE, which is kept from White's
. side: subtract for a white piece, add for a black one. MAKE and UNMAKE keep the score this way, so EVAL
. never walks the board.
SCSUB   LH      VPG
        LL      LO(SCPC)
        LMA
        CALL    PSQV
        LH      VPG
        LL      LO(SCPC)
        LAM
        ND      8
        JTZ     SCMIN
        JMP     SCPLUS
. EVAL: HL = 8000H + value for the side to move (scores are kept biased by 8000H so that an
. unsigned compare orders them and 0-x negates)
EVAL    LH      VPG
        LL      LO(ENDG)
        LCM
        LL      LO(SCORE)
        LEM
        LL      LO(SCORE)+1
        LDM
        LL      LO(PLIST)
        LAM
        ADC
        LLA
        LH      PSTH+1
        LAM
        CALL    ADDSX
        LH      VPG
        LL      LO(PLIST+16)
        LAM
        XR      70H
        ADC
        LLA
        LH      PSTH+1
        LAM
        XR      0FFH            ; CMA / INR A
        AD      1
        CALL    ADDSX
        LDA_    STM
        ORA
        CFZ     NEGDE
        LH      80H
        LL      0
        DADD_
        RET
. ADDSX: D:E += A, A a signed byte (sign-extended); EVAL's king-table terms.
ADDSX   LBA
        ADE
        LEA
        LAD
        AC      0
        LDA
        LAB
        ORA
        RFS
        LAD
        SU      1
        LDA
        RET
NEGDE   LAE
        XR      0FFH
        LEA
        LAD
        XR      0FFH
        LDA
        INXD_
        RET
. NEGHL: H:L = -H:L (two's complement).
NEGHL   LAL
        XR      0FFH
        LLA
        LAH
        XR      0FFH
        LHA
        INXH_
        RET
. SETEND: king tables for the end game when each side has no queen or a queen and at most a
. minor piece (Michniewski's rule)
SIDEOK  LD      0
        LE      0
        LB      16
SO1     LH      PLISTH
        LLC
        LAM
        CP      0CCH
        JTZ     SO3
        LLA
        LH      BRDH
        LAM
        ND      7
        CP      7
        JFZ     SO2
        LAD
        AD      1
        LDA
        JMP     SO3
SO2     CP      6
        JFZ     SO2B
        LAE
        AD      5
        LEA
        JMP     SO3
SO2B    CP      2
        JTZ     SO2C
        CP      5
        JFZ     SO3
SO2C    LAE
        AD      3
        LEA
SO3     LAC
        AD      1
        LCA
        LAB
        SU      1
        LBA
        JFZ     SO1
        LAD
        ORA
        LA      1
        RTZ
        LAE
        CP      4
        LA      1
        RTC
        XRA
        RET
. SETEND: ENDG = 80H (the end-game king table) when both sides qualify by SIDEOK, else 08H (middle game).
SETEND  LC      0
        CALL    SIDEOK
        STA_    MTMP
        LC      16
        CALL    SIDEOK
        LH      VPG
        LL      LO(MTMP)
        NDM
        LA      08H
        JTZ     SE1
        LA      80H
SE1     STA_    ENDG
        RET
.*** SEARCH (2026, completes 1979 H047D): negamax alpha-beta. In: ALPHA, BETA, DEPTH, PLY.
. Out: HL. DEPTH 0 = quiescence: stand pat, then captures. A soft-stack routine. The node's
. cells ALPHA..MVHI (12 bytes), which the 8080 pushed around each child, go to the frame of
. the node's ply (FSAVE/FLOAD: two pages, 6 bytes a ply on each).
SEARCH  CALL    NODEC           ;[8008] the 2200's SENTER: not needed, see SRRT
        LDA_    ABORT
        ORA
        JFZ     SRRET
        LL      LO(PLY)
        LAM
        CP      MAXPLY
        JFC     SREVAL
        LL      LO(MVPUT)       ; MVPUT >= MVLIM: evaluate
        LAM
        SU      LO(MVLIM)
        LL      LO(MVPUT)+1
        LAM
        SB      HI(MVLIM)
        JFC     SREVAL
        LL      LO(DEPTH)
        LAM
        ORA
        JTZ     QS
        CALL    CHKME
        STA_    INCHK
        ORA
        JTZ     SR1
        LL      LO(DEPTH)       ;check extension
        INRM_
SR1     XRA                     ;futility (2026): one ply from the leaves, quiet moves cannot
        STA_    FUTON           ;lift a score far below alpha
        LL      LO(DEPTH)
        LAM
        CP      1
        JFZ     SR1B
        LL      LO(INCHK)
        LAM
        ORA
        JFZ     SR1B
        CALL    EVAL
        LD      HI(150)         ;margin: 1.5 pawns
        LE      LO(150)
        DADD_
        SHLD_   FUTV,B
        LL      LO(FUTON)
        LMI     1
SR1B    CALL    SETKIL
        XRA
        STA_    CAPONL
        JMP     SRGEN
SREVAL  CALL    EVAL            ; (JNC EVAL: EVAL's RET returned for SEARCH)
        JMP     SRRT
QS      CALL    EVAL            ;stand pat
        LDH                     ; XCHG
        LEL
        LH      VPG
        LL      LO(BETA)
        LAE
        SUM
        LL      LO(BETA)+1
        LAD
        SBM
        JTC     QS1
        LHLDV   BETA
        JMP     SRRT
QS1     LL      LO(ALPHA)
        LAM
        SUE
        LL      LO(ALPHA)+1
        LAM
        SBD
        JFC     QS2
        SDE_    ALPHA
QS2     CALL    CHKME           ;(only when not cut off)
        STA_    INCHK
        CALL    NOKILL
        LL      LO(CAPONL)
        LMI     1
SRGEN   LH      VPG
        LL      LO(MVPUT)
        LAM
        LL      LO(MVCUR)
        LMA
        LL      LO(MVPUT)+1
        LAM
        LL      LO(MVCUR)+1
        LMA
        CALL    GEN
        LH      VPG
        LL      LO(MVPUT)
        LAM
        LL      LO(MVHI)
        LMA
        LL      LO(MVPUT)+1
        LAM
        LL      LO(MVHI)+1
        LMA
        XRA
        LL      LO(LEGAL)
        LMA
SRLOOP  CALL    PICK
        JTZ     SREND
        LDA_    DEPTH
        CP      1
        JFZ     SRMK
        LL      LO(FUTON)
        LAM
        ORA
        JTZ     SRMK
        LL      LO(LEGAL)
        LAM
        ORA
        JTZ     SRMK
        LHLDV   MVCUR
        INL_
        INL_
        LCM                     ; C: the flag (INL_ uses A)
        INL_
        LBM
        LAC
        ND      87H
        JFZ     SRMK
        LAB
        CP      40H
        JFC     SRMK
        LH      VPG             ; ALPHA >= FUTV: pruned
        LL      LO(FUTV)
        LEM
        LL      LO(FUTV)+1
        LDM
        LL      LO(ALPHA)
        LAM
        SUE
        LL      LO(ALPHA)+1
        LAM
        SBD
        JFC     SRNEXT          ;pruned
SRMK    LHLD_   MVCUR
        CALL    MAKE
        CALL    ILLEG
        JFZ     SRSKIP
        LH      VPG
        LL      LO(LEGAL)
        INRM_
        CALL    FSAVE           ; PUSH ALPHA, BETA, DEPTH, INCHK, MVCUR, MVHI
        LHLD_   ALPHA
        CALL    NEGHL
        XCHG_
        LHLD_   BETA
        CALL    NEGHL
        SHLD_   ALPHA,B
        SDEV    BETA
        LL      LO(DEPTH)
        LAM
        ORA
        JTZ     SR2
        SU      1
        LMA
SR2     LL      LO(PLY)
        INRM_
        JMP     SEARCH          ;[8008] the recursion: SRRT comes back to SR2R
SR2R    CALL    NEGHL
        SHLD_   SRSC,B          ; XCHG / ... / PUSH D / CALL UNMAKE / POP D
        CALL    FLOAD           ; POP MVHI (and MVPUT), MVCUR, INCHK, DEPTH, BETA, ALPHA
        CALL    UNMAKE
        LDE_    SRSC
        LL      LO(ABORT)
        LAM
        ORA
        JFZ     SRRET
        LL      LO(ALPHA)       ; score <= ALPHA: next
        LAM
        SUE
        LL      LO(ALPHA)+1
        LAM
        SBD
        JFC     SRNEXT
        LL      LO(BETA)        ; score >= BETA: cut-off
        LAE
        SUM
        LL      LO(BETA)+1
        LAD
        SBM
        JFC     SRCUT
        SDEV    ALPHA
        JMP     SRNEXT
SRCUT   CALL    KILUPD          ;beta cut-off
        LHLD_   BETA
        JMP     SRRT
SRSKIP  CALL    UNMAKE
SRNEXT  CALL    NEXTMV
        JMP     SRLOOP
SREND   LDA_    DEPTH
        ORA
        JTZ     SRRET
        LL      LO(LEGAL)
        LAM
        ORA
        JFZ     SRRET
        LL      LO(INCHK)
        LAM
        ND      1
        LH      80H             ;stalemate: draw
        LL      0
        JTZ     SRRT
        LDA_    PLY             ;mated: shorter is worse
        LEA
        LD      0
        LH      HI(MATEL)
        LL      LO(MATEL)
        DADD_
        JMP     SRRT
SRRET   LHLD_   ALPHA
        JMP     SRRT
. [8008] SRRT: SEARCH's return with its score in H:L. The 8008 cannot move a return address to
. memory (the 2200's SENTER/SRET); a node knows its caller by its ply: PLY 1 is ID's CALL (RET),
. a deeper node goes back to its parent's SR2R. D:E changed (free at both).
SRRT    LDH
        LEL
        LH      VPG
        LL      LO(PLY)
        LAM
        LHD
        LLE
        CP      1
        RTZ
        JMP     SR2R
. FSAVE / FLOAD: the node's 12 cells ALPHA..MVHI to and from its frame (FSAVE at PLY; FLOAD
. after the child returned, when PLY is the child's: at PLY-1). MVPUT = MVHI after FLOAD.
. [2200] the frames (40 x 12 bytes) lie in the screen copy's unused columns 80-127 of its 128-byte
. line slots: ply p in slot p/4 (slot 9 is the soft stack's: 9 -> 10), at 80 + 12*(p mod 4).
FSAVE   LDA_    PLY
        CALL    FIDX            ;[2200] two cells a turn (speed pass 2): the second into B, the first in A
FCS1    LH      VPG
        LAC
        AD      1
        LLA
        LBM
        LLC
        LAM
        LHD
        LLE
        LMA
        LAL
        AD      1
        LLA
        LMB
        LAL
        AD      1
        LEA
        LAC
        AD      2
        LCA
        CP      LO(ALPHA)+12
        JFZ     FCS1
        RET
. FLOAD: the frame of PLY-1 back into ALPHA..MVHI (see FSAVE above).
FLOAD   LDA_    PLY
        SU      1
        CALL    FIDX
FCL1    LHD
        LAE
        AD      1
        LLA
        LBM
        LLE
        LAM
        LH      VPG
        LLC
        LMA
        LAL
        AD      1
        LLA
        LMB
        LAL
        AD      1
        LCA
        LAE
        AD      2
        LEA
        LAC
        CP      LO(ALPHA)+12
        JFZ     FCL1
        LL      LO(MVHI)
        LAM
        LL      LO(MVPUT)
        LMA
        LL      LO(MVHI)+1
        LAM
        LL      LO(MVPUT)+1
        LMA
        RET
FIDX    LBA                     ; D:E = the frame of ply A; C = the first cell
        RLC                     ;[8008] 16 bytes a ply, 16 plies a page (FRAMES)
        RLC
        RLC
        RLC
        ND      0F0H
        LEA
        LAB
        RRC
        RRC
        RRC
        RRC
        ND      0FH
        AD      FRPG
        LDA
        LC      LO(ALPHA)
        RET
. PICK: best-scored move left to MVCUR (selection); once only 0-scored moves are left,
. INCHK+80H stops the scanning. Z if no move is left.
PICK    LDA_    INCHK           ;[2200] speed pass 2: INCHK first (ATEND leaves H:L = MVCUR); the scan
        LBA                     ; walks the score bytes, the end mark is MVHI + 3
        CALL    ATEND
        RTZ
        LAB
        ORA
        JTS     PKNZ
        SHLD_   PKBEST,C
        LHC
        OR      3               ; (A = L)
        LLA
        LBM                     ; B: the best score
        LAE
        OR      3
        LEA
        JMP     PK4
PK3     LAM
        CPB
        JTC     PK4
        JTZ     PK4
        LBA
        LAL
        ND      0FCH
        LLA
        SHLD_   PKBEST,C
        LHC
        OR      3
        LLA
PK4     LAL
        AD      4
        LLA
        JFC     PK2
        LAH
        AD      1
        LHA
PK2     LAL
        CPE
        JFZ     PK3
        LAH
        CPD
        JFZ     PK3
PK5     LAB
        ORA
        JFZ     PK6
        LH      VPG
        LL      LO(INCHK)
        LAM
        OR      80H
        LMA
PK6     LDE_    PKBEST
        LHLDV   MVCUR
        LAL
        CPE
        JFZ     PK7
        LAH
        CPD
        JTZ     PKNZ
PK7     CALL    SW1             ; the two 4-byte entries exchanged
        CALL    SW1
        CALL    SW1
        CALL    SW1
PKNZ    LA      1
        ORA
        RET
SW1     LBM                     ; swap (H:L) and (D:E), then both + 1 (within their entries)
        LCH
        LAL
        LHD
        LLE
        LDM
        LMB
        LBH
        LHC
        LLA
        LMD
        LDB
        LAL
        AD      1
        LLA
        LAE
        AD      1
        LEA
        RET
. killer moves: two quiet moves per ply that caused a cut-off, tried right after the captures
SETKIL  CALL    KILPTR
        LEM
        INL_
        LDM
        INL_
        LBM
        INL_
        LCM
        LH      VPG
        LL      LO(KIL1)
        LME
        LL      LO(KIL1)+1
        LMD
        LL      LO(KIL2)
        LMB
        LL      LO(KIL2)+1
        LMC
        RET
. KILPTR: H:L = this ply's killer slots, KILLS + 4 * PLY (two moves of two bytes).
KILPTR  LDA_    PLY
        ADA
        ADA
        AD      LO(KILLS)
        LLA
        LH      HI(KILLS)
        RET
. KILUPD: after a cut-off by a quiet move (no capture, no promotion, not en passant) that move becomes the
. ply's first killer and the old first the second; a move that is first already stays. The killer
. heuristic: S. G. Akl and M. M. Newborn, "The principal continuation and the killer heuristic", ACM
. Annual Conference 1977.
KILUPD  LDA_    MCAP
        ORA
        RFZ
        LL      LO(MFLAG)
        LAM
        ND      87H
        RFZ
        LL      LO(MFROM)
        LBM
        LL      LO(MTO)
        LCM
        CALL    KILPTR
        LAB
        CPM
        JFZ     KU1
        INL_
        LAC
        CPM
        RTZ
        DCL_
KU1     LEM
        INL_
        LDM
        INL_
        LME
        INL_
        LMD
        LAL
        SU      3
        LLA
        LMB
        INL_
        LMC
        RET
. NODEC: count a node; every 64 nodes check the clock
NODEC   LH      VPG
        LL      LO(TFRAC)       ;[8008] the counted clock: TIMER.TFRAC += TNODE
        LAM
        LL      LO(TNODE)
        ADM
        LL      LO(TFRAC)
        LMA
        LL      LO(TNODE)+1
        LAM
        LL      LO(TIMER)
        ACM
        LMA
        LL      LO(TIMER)+1
        LAM
        AC      0
        LMA
        LL      LO(NODES)
        LAM
        AD      1
        LMA
        JFZ     NC0
        LL      LO(NODES)+1
        LAM
        AD      1
        LMA
        JFZ     NC1
        LL      LO(NODES)+2
        LAM
        AD      1
        LMA
        JFZ     NC1
        LL      LO(NODES)+3
        LAM
        AD      1
        LMA
        JMP     NC1
NC0     ND      3FH
        RFZ
NC1     CALL    ELAPS
        LDH
        LEL
        LH      VPG
        LL      LO(TLIMIT)
        LAE
        SUM
        LL      LO(TLIMIT)+1
        LAD
        SBM
        RTC
        LL      LO(ABORT)
        LMI     1
        RET
. ELAPS: HL = ticks (1/60 s) since TSTART
ELAPS   LH      VPG
        LL      LO(TIMER)
        LEM
        LL      LO(TIMER)+1
        LDM
        LL      LO(TSTART)
        LAE
        SUM
        LEA
        LL      LO(TSTART)+1
        LAD
        SBM
        LHA
        LLE
        RET
.*** THINK (2026, completes 1979 GO H047D) ***
. legal root moves, opening book, then iterative deepening: depth 1, 2, 3 ... until the time
. for the move (S/B/N) runs out; each iteration starts with the best move of the one before.
THINK   XRA
        LH      VPG
        LL      LO(NODES)
        LMA
        LL      LO(NODES)+1
        LMA
        LL      LO(NODES)+2
        LMA
        LL      LO(NODES)+3
        LMA
        LL      LO(ABORT)
        LMA
        LL      LO(RKIND)
        LMA
        LL      LO(RDEP)
        LMA
        LL      LO(RLAST)
        LMA
        LL      LO(TIMER)
        LEM
        LL      LO(TIMER)+1
        LDM
        SDEV    TSTART
        LDEV    MODE
        SDEV    TLIMIT
        CALL    SETEND
        CELL    KILLS           ;[2200] the killers of MAXPLY plies (the 8080 filled 256 bytes)
        LB      MAXPLY*4
TK0     LMI     0FFH
        INL_
        LAB
        SU      1
        LBA
        JFZ     TK0
        CALL    GENLEG
        LH      VPG
        LL      LO(MVHI)
        LAM
        LL      LO(RMHI)
        LMA
        LL      LO(MVHI)+1
        LAM
        LL      LO(RMHI)+1
        LMA
        LL      LO(RMLO)
        LMI     LO(MVSTK)
        LL      LO(RMLO)+1
        LMI     HI(MVSTK)
        CALL    RSORT
        CELL    MVSTK
        CALL    SETBST
        LH      VPG             ; RMHI = MVSTK+4: only one move
        LL      LO(RMHI)
        LAM
        CP      LO(MVSTK+4)
        JFZ     TK1
        LL      LO(RMHI)+1
        LAM
        CP      HI(MVSTK+4)
        JFZ     TK1
        LL      LO(RKIND)
        LMI     2               ;only one move
        RET
TK1     CALL    BOOK
        RFZ
        LA      1
        STA_    CDEP
ID1     LH      VPG
        LL      LO(RALPHA)
        LMI     LO(LOWB)
        LL      LO(RALPHA)+1
        LMI     HI(LOWB)
        LL      LO(RMLO)
        LAM
        LL      LO(RIDX)
        LMA
        LL      LO(RBI)
        LMA
        LL      LO(RMLO)+1
        LAM
        LL      LO(RIDX)+1
        LMA
        LL      LO(RBI)+1
        LMA
ID2     LHLD_   RIDX
        CALL    MAKE
        LH      VPG
        LL      LO(ALPHA)
        LMI     LO(LOWB)
        LL      LO(ALPHA)+1
        LMI     HI(LOWB)
        LHLDV   RALPHA
        CALL    NEGHL
        SHLD_   BETA,B
        LL      LO(CDEP)
        LAM
        SU      1
        LL      LO(DEPTH)
        LMA
        LL      LO(PLY)
        LMI     1
        LL      LO(RMHI)
        LAM
        LL      LO(MVPUT)
        LMA
        LL      LO(RMHI)+1
        LAM
        LL      LO(MVPUT)+1
        LMA
        CALL    SEARCH
        CALL    NEGHL
        SHLD_   IDSC,B          ; PUSH H / CALL UNMAKE / POP D
        CALL    UNMAKE
        LDE_    IDSC
        LL      LO(ABORT)
        LAM
        ORA
        JFZ     IDAB
        LL      LO(RALPHA)
        LAM
        SUE
        LL      LO(RALPHA)+1
        LAM
        SBD
        JFC     ID3
        SDEV    RALPHA
        LL      LO(RIDX)
        LAM
        LL      LO(RBI)
        LMA
        LL      LO(RIDX)+1
        LAM
        LL      LO(RBI)+1
        LMA
ID3     LH      VPG             ; RIDX + 4
        LL      LO(RIDX)
        LAM
        AD      4
        LMA
        LEA
        LL      LO(RIDX)+1
        LAM
        AC      0
        LMA
        LDA
        LL      LO(RMHI)
        LAM
        CPE
        JFZ     ID2
        LL      LO(RMHI)+1
        LAM
        CPD
        JFZ     ID2
        CALL    RFRONT          ;best first next time
        LHLD_   RMLO
        CALL    SETBST
        LH      VPG
        LL      LO(RALPHA)
        LAM
        LL      LO(RSC)
        LMA
        LL      LO(RALPHA)+1
        LAM
        LL      LO(RSC)+1
        LMA
        LL      LO(CDEP)
        LAM
        LL      LO(RDEP)
        LMA
        LL      LO(RSC)         ; a mate found (RSC >= 9770H): stop
        LAM
        SU      70H
        LL      LO(RSC)+1
        LAM
        SB      97H
        RFC
        LL      LO(RSC)         ; mated (RSC < 6891H): stop
        LAM
        SU      91H
        LL      LO(RSC)+1
        LAM
        SB      68H
        RTC
        CALL    ELAPS           ;half the time used: stop
        LAL
        ADL
        LEA
        LAH
        ACH
        LDA
        LH      VPG
        LL      LO(TLIMIT)
        LAE
        SUM
        LL      LO(TLIMIT)+1
        LAD
        SBM
        RFC
        LL      LO(CDEP)
        LAM
        CP      30
        RFC
        AD      1
        LMA
        JMP     ID1
IDAB    LH      VPG             ;time out in an iteration
        LL      LO(RBI)
        LAM
        LL      LO(RMLO)
        CPM
        JFZ     IDAB1
        LL      LO(RBI)+1
        LAM
        LL      LO(RMLO)+1
        CPM
        RTZ
IDAB1   LHLD_   RBI
        CALL    SETBST
        LH      VPG
        LL      LO(RALPHA)
        LAM
        LL      LO(RSC)
        LMA
        LL      LO(RALPHA)+1
        LAM
        LL      LO(RSC)+1
        LMA
        LL      LO(RLAST)
        LMI     1
        RET
. SETBST: the root move at H:L (three bytes) to RBEST, the move the program will play.
SETBST  LD      HI(RBEST)
        LE      LO(RBEST)
        LC      3
        JMP     COPYC
. RSORT: sort the root moves by their order score once, before the first iteration: the root list becomes
. the current list and the search's own selection (PICK, the best remaining entry to the front; NEXTMV)
. runs through it to the end.
RSORT   LH      VPG
        LL      LO(RMLO)
        LAM
        LL      LO(MVCUR)
        LMA
        LL      LO(RMLO)+1
        LAM
        LL      LO(MVCUR)+1
        LMA
        LL      LO(RMHI)
        LAM
        LL      LO(MVHI)
        LMA
        LL      LO(RMHI)+1
        LAM
        LL      LO(MVHI)+1
        LMA
        XRA
        LL      LO(INCHK)
        LMA
RS1     CALL    PICK
        RTZ
        CALL    NEXTMV
        JMP     RS1
. RFRONT: move entry RBI to RMLO, the others down
. [2200] the entry is swapped down one entry at a time: the same order as the 8080's block move, in a
. third of the code (4-byte entries; the place kept in RFP, across a page boundary as well)
RFRONT  LDE_    RBI             ; D:E: the entry's place now
RF1     LHLD_   RMLO
        LAL
        CPE
        JFZ     RF2
        LAH
        CPD
        RTZ                     ; at the front
RF2     LAE                     ; H:L = D:E - 4, the entry before
        SU      4
        LLA
        LAD
        SB      0
        LHA
        SHLD_   RFP,C
        LHC
        LLA
        CALL    SW1             ; the two entries exchanged
        CALL    SW1
        CALL    SW1
        CALL    SW1
        LDE_    RFP
        JMP     RF1
