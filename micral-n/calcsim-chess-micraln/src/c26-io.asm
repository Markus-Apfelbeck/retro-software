.*** BOOK (2026): lines from the start position; all lines whose first moves are the game's
. moves offer their next move; one is picked by the clock.
BOOK    LDA_    BOOKOK
        ORA
        RTZ
        LL      LO(NPLY)+1
        LAM
        ORA
        JFZ     BKNO
        LL      LO(NPLY)
        LAM
        CP      16
        JFC     BKNO
        LL      LO(TMPW)
        LMA
        XRA
        LL      LO(NCAND)
        LMA
        CELL    BOOKT
BK1     LAM
        CP      0FEH
        JTZ     BK5
        SHLD_   BKSTRT,B        ; PUSH H (the line's start): A = its L, B = its H
        LDA
        LL      LO(TMPW)
        LCM                     ; C: the game's moves to match
        LHB
        LLD
        LE      LO(GAME)        ; E: in the game record (its first page: at most 16 moves)
BK2     LAC
        ORA
        JTZ     BK3
        LAM
        CP      0FFH
        JTZ     BKSKIP
        CALL    BKCMP           ; from
        JFZ     BKSKIP
        CALL    BKCMP           ; to
        JFZ     BKSKIP
        INE_                    ; (the flag)
        LAC
        SU      1
        LCA
        JMP     BK2
BK3     LAM
        CP      0FFH
        JTZ     BKSKIP
        LDH                     ; XCHG: D:E = the book's next move
        LEL
        LDA_    NCAND
        CP      16
        JFC     BKSKIP
        LBA
        AD      1
        LMA
        LAB
        ADA
        AD      LO(CAND)
        LLA
        LME
        INL_
        LMD
BKSKIP  LHLD_   BKSTRT          ; POP H
BK4     LAM
        LBA
        INXH_
        LAB
        CP      0FFH
        JFZ     BK4
        JMP     BK1
BK5     LDA_    NCAND
        ORA
        JTZ     BKNO
        LBA
        LL      LO(TIMER)
        LAM
BK6     CPB
        JTC     BK7
        SUB
        JMP     BK6
BK7     ADA
        AD      LO(CAND)
        LLA
        LEM
        INL_
        LDM
        LHD                     ; B, C: the book move
        LLE
        LBM
        INXH_
        LCM
        LHLD_   RMLO
BK8     LDH
        LEL
        LH      VPG
        LL      LO(RMHI)
        LAM
        CPE
        JFZ     BK8A
        LL      LO(RMHI)+1
        LAM
        CPD
        JTZ     BKNO
BK8A    LHD
        LLE
        LAM
        CPB
        JFZ     BK9
        INL_
        LAM
        CPC
        JFZ     BK9
        DCL_
        CALL    SETBST
        LA      1
        STA_    RKIND
        ORA
        RET
BK9     LAL
        ND      0FCH
        AD      4
        LLA
        LAH
        AC      0
        LHA
        JMP     BK8
BKNO    XRA
        RET
. BKCMP: Z if the book's byte at H:L is the game record's byte at E; then both advance
. ([2200] the 8080's LDAX D / CMP M / INX H / INX D)
BKCMP   LAM                     ;[8008] H:L kept in B:D (free in BK2's loop)
        LDL
        LBH
        LH      HI(GAME)
        LLE
        CPM
        LHB
        LLD
        RFZ
        INXH_
        INE_
        XRA                     ; Z
        RET
.*** SHOWMV: MC : 64-44 (e2-e4) and the search ***
SHOWMV  CELL    TXMC
        CALL    STRG
        LDA_    RBEST+2
        ND      40H
        JTZ     SM1
        LL      LO(RBEST+1)
        LAM
        ND      0FH
        CP      6
        CELL    TXOO
        JTZ     SM0
        CELL    TXOOO
SM0     CALL    STRG
        JMP     SM2
SM1     LDA_    RBEST
        CALL    PRMC
        LB      '-'
        CALL    WH1
        LDA_    RBEST+1
        CALL    PRMC
SM2     LB      ' '
        CALL    WH1
        LB      '('
        CALL    WH1
        LDA_    RBEST
        CALL    PRALG
        LB      '-'
        CALL    WH1
        LDA_    RBEST+1
        CALL    PRALG
        LDA_    RBEST+2
        ND      7
        JTZ     SM3
        LCA
        LB      '='
        CALL    WH1
        LAC
        AD      LO(PLET)
        LLA
        LH      TABPG
        LBM
        CALL    WH1
SM3     LB      ')'
        CALL    WH1
        CALL    CROUT
        LDA_    RKIND
        CELL    TXBOOK
        CP      1
        JTZ     H01DA
        CELL    TXONLY
        CP      2
        JTZ     H01DA
        CELL    TXDEP
        CALL    STRG
        LDA_    RDEP
        LLA
        LH      0
        CALL    PRDEC
        LDA_    RLAST
        ORA
        CELL    TXPART
        CFZ     STRG
        CELL    TXNOD
        CALL    STRG
        CELL    NODES
        CALL    PRD32
        LB      ','
        CALL    WH1
        LB      ' '
        CALL    WH1
        LHLD_   RTIME
        CALL    PRTIM
        CELL    TXSEC
        CALL    STRG
        CALL    PRSCR
        JMP     CROUT
. PRMC: print square A in MicroChess's notation, two digits, row and column as the board shows them
. (XMASK turns the square with the board), as the 1979 program printed its moves.
PRMC    LH      VPG
        LL      LO(XMASK)
        XRM
        LCA
        SRC
        SRC
        SRC
        SRC
        ND      7
        AD      '0'
        LBA
        CALL    WH1
        LAC
        ND      7
        AD      '0'
        LBA
        JMP     WH1
. PRALG: print square A (0x88: the rank in the high nibble, the file in the low) as a file letter a-h and a
. rank digit 1-8.
PRALG   LCA
        ND      7
        AD      'a'
        LBA
        CALL    WH1
        LAC
        SRC
        SRC
        SRC
        SRC
        ND      7
        AD      '1'
        LBA
        JMP     WH1
. PRSCR: the score in pawns from the mover's view
PRSCR   LHLD_   RSC
        LAH                     ; - 8000H
        SU      80H
        LHA
        ORA
        LB      '+'
        JFS     PS1
        CALL    NEGHL
        LB      '-'
PS1     CALL    WH1
        LAL                     ; HL >= 6000: mate
        SU      LO(6000)
        LAH
        SB      HI(6000)
        JTC     PS2
        CELL    TXMATE
        JMP     STRG
PS2     LD      0
        LE      100
        CALL    DIV16
        XCHG_                           ;[8008] PUSH D: a cell
        SHLD_   PSREM,B
        LHD
        LLE
        CALL    PRDEC
        LB      '.'
        CALL    WH1
        LHLD_   PSREM                   ;[8008] POP H
        LAL
        CP      10
        JFC     PRDEC
        LB      '0'
        CALL    WH1
. PRDEC: HL in decimal. [8008] not recursive: the digits onto DIGB, then printed from the last
PRDEC   LDH
        LEL
        LH      CONPG
        LL      LO(DIGP)
        LMI     LO(DIGB)
        LHD
        LLE
PD1     LE      10
        CALL    DIV16                   ; HL / 10: the digit in E
        LAE
        AD      '0'
        LBA
        LDH
        LEL
        CALL    PDPUSH
        LHD
        LLE
        LAH
        ORL
        JFZ     PD1
. PDPOP: the digits on DIGB printed, the last pushed first
PDPOP   LH      CONPG
        LL      LO(DIGP)
        LAM
        CP      LO(DIGB)
        RTZ
        SU      1
        LMA
        LLA
        LBM
        CALL    WH1
        JMP     PDPOP
. PDPUSH: B onto DIGB (A, H:L changed)
PDPUSH  LH      CONPG
        LL      LO(DIGP)
        LAM
        LLA
        LMB
        AD      1
        LL      LO(DIGP)
        LMA
        RET
. PRTIM: HL ticks as seconds with one decimal
PRTIM   LD      0
        LE      60
        CALL    DIV16
        XCHG_                           ;[8008] PUSH D: a cell
        SHLD_   PSREM,B
        LHD
        LLE
        CALL    PRDEC
        LB      '.'
        CALL    WH1
        LHLD_   PSREM                   ;[8008] POP H
        LD      0
        LE      6
        CALL    DIV16
        JMP     PRDEC
. DIV16: HL/E: HL quotient, DE remainder. [8008] the divisor is below 256 at every call (D = 0),
. so B counts the 16 steps (the 2200 kept the count on the soft stack)
DIV16   LCE
        LD      0
        LE      0
        LB      16
DV1     LAL                     ; DAD H
        ADL
        LLA
        LAH
        ACH
        LHA
        LAE                     ; RAL (through the carry): A + A + carry
        ACE
        LEA
        LAD
        ACD
        LDA
        LAE
        SUC
        LAD
        SB      0
        JTC     DV2
        LAE
        SUC
        LEA
        LAD
        SB      0
        LDA
        LAL                     ; INX H (bit 0 is 0 after the doubling)
        OR      1
        LLA
DV2     DCB
        JFZ     DV1
        RET
. PRD32: the 4-byte number at HL in decimal
PRD32   LD      HI(CAND)
        LE      LO(CAND)
        LC      4
        CALL    COPYC
        LH      CONPG           ;[8008] the digits onto DIGB (the 2200: the soft stack, 0FFH below)
        LL      LO(DIGP)
        LMI     LO(DIGB)
PR1     LH      VPG
        LL      LO(PRP)
        LMI     LO(CAND+3)
        LL      LO(PRC)
        LMI     4
        LE      0
PR2     LH      VPG             ; (the 8080's H:L and C in cells: DIV16 changes all registers)
        LL      LO(PRP)
        LLM
        LAM
        LHE
        LLA
        LD      0
        LE      10
        CALL    DIV16
        LBL
        LH      VPG
        LL      LO(PRP)
        LLM
        LMB
        DCL_
        LL      LO(PRP)
        LMA
        LL      LO(PRC)
        LAM
        SU      1
        LMA
        JFZ     PR2
        LAE
        AD      '0'
        LBA
        CALL    PDPUSH
        LH      VPG
        LL      LO(CAND)
        LAM
        LL      LO(CAND+1)
        ORM
        LL      LO(CAND+2)
        ORM
        LL      LO(CAND+3)
        ORM
        JFZ     PR1
        JMP     PDPOP
.*** P n: perft (2026), counts the leaf positions of the legal move tree n plies deep ***
PERFC   LDA_    INBUF+2
        SU      '1'
        CP      9
        JFC     H012C
        AD      1
        STA_    DEPTH
        XRA
        LL      LO(PCNT)
        LMA
        LL      LO(PCNT+1)
        LMA
        LL      LO(PCNT+2)
        LMA
        LL      LO(PCNT+3)
        LMA
        LL      LO(TIMER)
        LEM
        LL      LO(TIMER)+1
        LDM
        SDEV    TSTART
        LL      LO(MVPUT)
        LMI     LO(MVSTK)
        LL      LO(MVPUT)+1
        LMI     HI(MVSTK)
        CALL    NOKILL
        XRA                     ;[2200] PLY 0: PERFT keeps its nodes in SEARCH's frames
        STA_    PLY
        CALL    PERFT
        CELL    PCNT
        CALL    PRD32
        CELL    TXNODES
        CALL    STRG
        CALL    ELAPS
        CALL    PRTIM
        CELL    TXS
        CALL    H01DA
        JMP     H0075
PERFT   CALL    CHKME           ;[8008] the 2200's SENTER: not needed, see PFRET
        STA_    INCHK
        XRA
        LL      LO(CAPONL)
        LMA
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
PF1     CALL    ATEND
        JTZ     PFRET
        CALL    MAKE
        CALL    ILLEG
        JFZ     PF3
        LDA_    DEPTH
        CP      1
        JFZ     PF2
        LL      LO(PCNT)
        INRM_
        JFZ     PF3
        LL      LO(PCNT+1)
        INRM_
        JFZ     PF3
        LL      LO(PCNT+2)
        INRM_
        JFZ     PF3
        LL      LO(PCNT+3)
        INRM_
        JMP     PF3
PF2     CALL    FSAVE           ;[2200] the node's cells to its frame (the 8080 pushes DEPTH, INCHK,
        LH      VPG             ; MVCUR, MVHI): the frame of PLY, then PLY + 1 for the child
        LL      LO(DEPTH)
        LAM
        SU      1
        LMA
        LL      LO(PLY)
        INRM_
        JMP     PERFT           ;[8008] the recursion: PFRET comes back to PF2R
PF2R    CALL    FLOAD           ; (MVPUT = MVHI, PLY back)
PF3     CALL    UNMAKE
        CALL    NEXTMV
        JMP     PF1
. [8008] FENDOT: a FEN typed on the replica keyboard (capitals only, contract 1.2, 6.2). In the board
. field a period makes the next letter small (.P = p, a black pawn); after the board field every
. letter but K and Q is small (side W/B, the en passant square), and .K .Q are black's castling.
. A FEN typed in small letters passes unchanged. In: H:L at the field; the line is rewritten in place.
FENDOT  LEL                     ; E: where the next character goes (the line is on one page)
        LC      0               ; C: 0 in the board field
FD1     LAM
        CP      ' '
        JFZ     FD1A
        LC      1
FD1A    CP      '.'
        JFZ     FD2
        INL
        LAM
        OR      20H
        JMP     FD3
FD2     CP      'A'
        JTC     FD3
        CP      'Z'+1
        JFC     FD3
        LBA
        LAC
        ORA
        LAB
        JTZ     FD3
        CP      'K'
        JTZ     FD3
        CP      'Q'
        JTZ     FD3
        OR      20H
FD3     LBA
        LAL
        LLE
        LMB
        LLA
        INL
        INE
        LAB
        CP      015
        JFZ     FD1
        RET
. [8008] PFRET: PERFT's return. The 8008 cannot move a return address to memory (the 2200's
. SENTER/SRET); a node knows its caller by its ply: PLY 0 is the caller's CALL (RET), a deeper
. node goes back to its parent's PF2R.
PFRET   LDA_    PLY
        ORA
        RTZ
        JMP     PF2R
.*** F fen: set up a position (2026) ***
. [2200] the line's pointer is L on the input page (E while PUTPC needs E)
FENCMD  CELL    INBUF+1         ;[8008] the replica keyboard has no small letters: FENDOT first
        CALL    SKIPSP
        CALL    FENDOT
        CELL    INBUF+1
        CALL    SKIPSP
        LEL
        CALL    CLRPOS
        LH      VPG
        LL      LO(PFROM)
        LMI     1
        LL      LO(PTO)
        LMI     17
        LD      70H
FN1     LH      HI(INBUF)
        LLE
        LBM
        INE_
        LAB
        CP      ' '
        JTZ     FN5
        CP      015
        JTZ     FNBAD
        CP      '/'
        JFZ     FN2
        LAD
        ND      0F0H
        SU      10H
        LDA
        JMP     FN1
FN2     CP      '1'
        JTC     FNBAD
        CP      '9'
        JFC     FN3
        SU      '0'
        ADD
        LDA
        JMP     FN1
FN3     CALL    FENPC
        JFZ     FNBAD
        LAD
        ND      88H
        JFZ     FNBAD
        LAB
        ND      7
        CP      3
        JFZ     FN4
        LAB
        ND      8
        ADA
        LCA
        JMP     FN4B
FN4     LAB
        ND      8
        LH      VPG
        LL      LO(PFROM)
        JTZ     FN4A
        LL      LO(PTO)
FN4A    LCM
        INRM_
        LAC
        ND      0FH
        JTZ     FNBAD
FN4B    LH      VPG
        LL      LO(FNP)
        LME
        LED
        CALL    PUTPC
        LAD
        AD      1
        LDA
        LH      VPG
        LL      LO(FNP)
        LEM
        JMP     FN1
FN5     LH      HI(INBUF)
        LLE
        CALL    SKIPSP
        LAM
        OR      20H
        LB      0
        CP      'w'
        JTZ     FN6
        LB      8
        CP      'b'
        JFZ     FNBAD
FN6     LEL
        LAB
        STA_    STM
        LH      HI(INBUF)
        LLE
        INL_
        CALL    SKIPSP
        LC      0
FN7     LAM
        LBA
        INL_
        LAB
        CP      'K'
        LB      1
        JTZ     FN8
        CP      'Q'
        LB      2
        JTZ     FN8
        CP      'k'
        LB      4
        JTZ     FN8
        CP      'q'
        LB      8
        JTZ     FN8
        CP      '-'
        JTZ     FN7
        DCL_
        JMP     FN9
FN8     LAC
        ORB
        LCA
        JMP     FN7
FN9     LEL
        LAC
        STA_    CASTL
        LH      HI(INBUF)
        LLE
        CALL    SKIPSP
        LAM
        CP      'a'
        JTC     FN10
        CP      'i'
        JFC     FN10
        CALL    ALGSQL
        STA_    EPSQ
FN10    LDA_    PLIST
        CP      0CCH
        JTZ     FNBAD
        LL      LO(PLIST+16)
        LAM
        CP      0CCH
        JTZ     FNBAD
        CALL    FIXCR
        XRA
        STA_    HMC
        LL      LO(BOOKOK)
        LMA
        CALL    NEWGM
        JMP     H0072
FNBAD   CALL    NEWPOS          ; (FNBADP's POP H: nothing was pushed here)
        JMP     H012C
. FENPC: the piece code of the FEN letter in A (Forsyth-Edwards Notation, as specified by S. J. Edwards in
. the PGN standard, 1994): B = 1 P, 2 N, 3 K, 5 B, 6 R, 7 Q, plus 8 for a black (lower-case) piece; Z on a
. piece letter, NZ on any other character.
FENPC   LC      0
        CP      'a'
        JTC     FP1
        SU      20H
        LC      8
FP1     LB      1
        CP      'P'
        JTZ     FP2
        LB      2
        CP      'N'
        JTZ     FP2
        LB      3
        CP      'K'
        JTZ     FP2
        LB      5
        CP      'B'
        JTZ     FP2
        LB      6
        CP      'R'
        JTZ     FP2
        LB      7
        CP      'Q'
        RFZ
FP2     LAB
        ORC
        LBA
        XRA
        RET
. FIXCR: no castling right without king and rook
FIXCR   LE      LO(CRCHK)
FX1     LH      TABPG
        LLE
        LAM
        ORA
        RTZ
        LCA
        INL_
        LDM
        INL_
        LBM
        INL_
        LEL
        LH      BRDH
        LLD
        LAB
        CPM
        JTZ     FX1
        LAC
        XR      0FFH
        LH      VPG
        LL      LO(CASTL)
        NDM
        LMA
        JMP     FX1
HELP    CELL    TXHELP
HL1     LAM
        ORA
        JTZ     H0075
        CALL    H01DA
        INXH_
        JMP     HL1
