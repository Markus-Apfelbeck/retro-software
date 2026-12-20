. ================================================================================================
. MicroChess for the Micral N: the 1976 algorithm on the R2E Micral N (Intel 8008):
. MicroChess for the Datapoint 2200 (Datapoint 2200 Version II) translated to the 8008; [8008] marks every change.
. MicroChess for the Datapoint 2200: the 1976 algorithm on the Datapoint 2200 Version II.
. A port of MicroChess for the Poly-88 (CHESS51 restored after the MicroChess algorithm, Poly-88, 1 Dec 2026),
. routine by routine, keeping its algorithm, its tables, its texts and its weaknesses.
.
. Copyright 1976 Peter Jennings benlo.com
. MIT License (MicroChess derivation; the 2026 additions too):
. Permission is hereby granted, free of charge, to any person obtaining a copy of this software
. and associated documentation files (the "Software"), to deal in the Software without
. restriction, including without limitation the rights to use, copy, modify, merge, publish,
. distribute, sublicense, and/or sell copies of the Software, and to permit persons to whom the
. Software is furnished to do so, subject to the following conditions:
. The above copyright notice and this permission notice shall be included in all copies or
. substantial portions of the Software.
. THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING
. BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND
. NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM,
. DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
. OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.
.
. Labels: the 8080 edition's labels are kept (H0xxx = the 1979 transcription's addresses); the
. MicroChess cells keep their 1979 names and their order, on one page (CPAGE) here, so that every
. table index of the 8080 code is an 8-bit offset on that page. Routines on the generator's
. recursion keep their return addresses on the soft stack ([8008] SCALL/SRET, ed1976.inc).
. Syntax: dp2200asm, extended dialect (Datapoint mnemonics: LAB = A from B, LA n = A immediate,
. AD/SU/ND/XR/OR/CP n immediate, JTZ/JFZ = jump if Z true/false, RTC = return if carry ...).
. ================================================================================================
. (head.inc, ed1976.inc and micral.inc come before this file; build.sh joins them)
START   CALL    SINIT
        CALL    CINIT
        LH      CONPG           ;[8008] no clock: level 7 stays disabled while KEYIN waits
        LL      LO(RTCEN)
        LMI     1
        CALL    CROUT
        CELL    H0B6D
        CALL    H01DA
        CELL    H0B93
        CALL    H01DA
        CELL    H0BB9
        CALL    H01DA
        CELL    TXCOPY          ;[2200] the licence line and the edition line
        CALL    H01DA
        CELL    TXCOP2          ;[8008] its second line
        CALL    H01DA
        CELL    TXPORT
        CALL    H01DA
H0018   CALL    CROUT
        CALL    H05AF
        LA      LO(H0A95)
        STA_    H0A7D
        LA      HI(H0A95)
        STA_    H0A7D+1
        LA      LO(H0ACB)
        STA_    H0A7F
        LA      HI(H0ACB)
        STA_    H0A7F+1
        LA      LO(H0B01)
        STA_    H0A79
        LA      HI(H0B01)
        STA_    H0A79+1
        LA      LO(H0B37)
        STA_    H0A7B
        LA      HI(H0B37)
        STA_    H0A7B+1
        XRA
        STA_    H0A74
        STA_    H0A78
        STA_    H0A82
        STA_    H0A81
        STA_    H0A75
        STA_    H0A76
        LA      10H
        STA_    H0A77
        LA      0EEH
        STA_    H0A4D
        STA_    H0A4E
        CELL    H0BF5
        CALL    STRG
        CALL    WH0
        CALL    WH1
        LAB
        SRC
        JFC     H006F
        LA      1
        STA_    H0A82
        CALL    H05C3
H006F   CALL    H0242
H0072   CALL    CROUT
H0075   CALL    SINIT           ; LXI SP: the soft stack empty; the 8008's stack is a ring
        LA      0               ; the second stack empty (LXI H,H0DE6 / SHLD H0A59)
        STA_    H0A59
        LA      20H
        STA_    H0C20
        STA_    H0C20+1
        CELL    H0C10
        CALL    STRG
        CALL    H0320
        CALL    CROUT
        LDA_    H0D0A
        CP      'G'
        JTZ     H00D7
        CP      'D'
        JTZ     H0342
        CP      'E'
        JTZ     H022C
        CP      'S'
        JTZ     H01E1
        CP      'O'
        JTZ     H03D1
        CP      'R'
        JTZ     H0220
        CP      'A'
        JTZ     H02F1
        CP      'N'
        JTZ     H0305
        CALL    H0168
        LDA_    H0D0A+5
        CP      'M'
        JTZ     H0126
        CP      '='
        JTZ     H0348
        CP      015
        JFZ     H012C
        CALL    H086D
H00D4   CALL    H0242           ; patched by A (CALL) and N (three no-ops)
H00D7   CALL    H047D           ; ** G Command **
        LDA_    H0A78
        ORA
        JTZ     H00F4
        LA      4FH             ; LXI H,204FH / SHLD H0C10+0EH
        STA_    H0C10+0EH
        LA      20H
        STA_    H0C10+0FH
        LA      20H             ; LXI H,4F20H / SHLD H0C10+0BH
        STA_    H0C10+0BH
        LA      4FH
        STA_    H0C10+0CH
        XRA
        STA_    H0A78
        JMP     H0102
H00F4   CALL    MVTXT
        CALL    CHKTST
        LDA_    H0A4F
        CP      0FFH
        JTZ     H0138
H0102   CELL    H0C10+6
        CALL    STRG
        LDA_    H0A81
        CP      0FFH
        JTZ     H0317
        LDA_    H0A74
        ORA
        JTZ     H011D
H0117   CELL    H0CAE
        CALL    STRG
H011D   CALL    CROUT
H0120   CALL    H0242           ; patched by A and N
        JMP     H0075
H0126   CALL    H086D           ; ** MOVE **
        JMP     H0075
H012C   CELL    H0C23           ; ** Input error **
        CALL    STRG
        CALL    CROUT
        JMP     H0075
H0138   CELL    H0C30           ; ** CHKMT YOU WIN **
        CALL    H01DA
H013E   CALL    H0242
        CALL    CROUT
        CELL    H0C47
        CALL    STRG
        CALL    WH0
        CALL    WH1
        LAB
        CP      'Y'
        JFZ     H01C8
        CALL    CROUT
        JMP     H0018
STRG    LAM                     ; print to 0DH (INX H: 16 bits, the texts span pages)
        CP      015
        RTZ
        LBA
        CALL    WH1
        LAL
        AD      1
        LLA
        LAH
        AC      0
        LHA
        JMP     STRG
. H0168: the typed squares (FF-TT) into H0A50/H0A51/H0A4E and the piece on FF into H0A4D/H0A4F
H0168   CELL    H0D0A
        LBM
        LL      LO(H0D0A+1)
        LCM
        CALL    H0199
        STA_    H0A50
        CELL    H0D0A+3
        LBM
        LL      LO(H0D0A+4)
        LCM
        CALL    H0199
        STA_    H0A51
        STA_    H0A4E
        LDA_    H0A50
        LBA
        CELL    H0A0C
H0185   LAM
        CPB
        JTZ     H0191
        LAL
        SU      1
        LLA
        CP      LO(H09EC)
        JFZ     H0185
        JMP     H012C
H0191   LAL
        SU      LO(H09ED)
        STA_    H0A4D
        STA_    H0A4F
        RET
. H0199: two digits (B, C; the 8080 took L, H) to a square; not a square: Input error
H0199   LAB
        ND      0FH
        SLC                     ; RAL x4 after ANI (carry 0): a shift by four
        SLC
        SLC
        SLC
        LDA
        LAC
        ND      0FH
        ORD
        LDA
        ND      88H
        JFZ     H012C
        LAD
        RET
H01C8   CALL    CROUT           ; ** End of game **
        CALL    CROUT
        CELL    H0C5B
        CALL    H01DA
        CALL    WH0
        HALT                    ;[8008] JMP 0 (the Poly-88 monitor): the processor stops; INIT starts anew
        JMP     START
. H01DA (1979): print the text at H:L (STRG) and a new line.
H01DA   CALL    STRG
        CALL    CROUT
        RET
H01E1   CALL    CROUT           ; ** S Command **
        CELL    H0BDF
        CALL    STRG
        CALL    WH0
        CALL    WH1
        LAB
        CP      'S'
        JTZ     H0203
        CP      'B'
        JTZ     H020A
        CP      'N'
        JTZ     H0211
        JMP     H012C
H0203   LB      0
        LC      0FFH
        JMP     H0215
H020A   LB      0
        LC      0FBH
        JMP     H0215
H0211   LB      8
        LC      0FBH
H0215   LAB
        STA_    H071E
        LAC
        STA_    H0861
        JMP     H0072
H0220   CALL    CROUT           ; ** RESIGN **
        CELL    H0C7E
        CALL    STRG
        JMP     H013E
H022C   CALL    H05C3           ; ** EXCHG **
        LDA_    H0A82
        ORA
        JTZ     H023A
        XRA
        JMP     H023C
H023A   LA      1
H023C   STA_    H0A82
        JMP     H0075
. H0242: the board, in the board window (rows 0-9); the 1979 routine's two leading new lines are
. not needed there
H0242   CALL    WINB
        LD      0
        CELL    H0CB6
        CALL    H01DA
H0250   LB      21H             ; (the 1979 'LXI H,H0CD2 / NOP NOP NOP' had no effect)
        CALL    WH1
        LB      20H
        CALL    WH1
H0265   CELL    H0A0C
H026A   LAM
        CPD
        JTZ     H02B8
        LAL
        SU      1
        LLA
        CP      LO(H09EC)
        JFZ     H026A
        LAD                     ; an empty square: ':' on the odd colour
        ND      0FH
        LEA
        LAD
        ND      0F0H
        SRC
        SRC
        SRC
        SRC
        ADE
        SRC                     ; RAR: bit 0 into the carry
        JTC     H0289
        LB      20H
        JMP     H028B
H0289   LB      3AH
H028B   CALL    WH1
        CALL    WH1
H0291   LB      20H
        CALL    WH1
        LAD
        AD      1
        LDA
        ND      0FH
        CP      8
        JFZ     H0265
        LB      21H
        CALL    WH1
        CALL    CROUT
        LAD
        AD      8
        LDA
        JFS     H0250
        CELL    H0CEE
        CALL    H01DA
        JMP     WIND
H02B8   LAL                     ; C = the slot
        SU      LO(H09ED)
        LCA
        CP      10H
        JFC     H02D3
        LDA_    H0A82
        ORA
        JFZ     H02CC
H02C5   LDA_    H0A83
        LBA
        JMP     H02DD
H02CC   LDA_    H0A84
        LBA
        JMP     H02DD
H02D3   LDA_    H0A82
        ORA
        JFZ     H02C5
        JMP     H02CC
H02DD   CALL    WH1
        LAC
        ND      0FH
        AD      LO(H0A85)
        LLA
        LH      CPG
        LBM
        CALL    WH1
        JMP     H0291
H02F1   LA      046H            ; ** A Command **: CALL H0242 into H00D4 and H0120
        STA_    H00D4
        STA_    H0120
        LA      LO(H0242)
        STA_    H00D4+1
        STA_    H0120+1
        LA      HI(H0242)
        STA_    H00D4+2
        STA_    H0120+2
        JMP     H0072
H0305   LA      0300            ; ** N Command **: no-ops (LAA) there (the 8080 stored 0 = NOP)
        STA_    H00D4
        STA_    H00D4+1
        STA_    H00D4+2
        STA_    H0120
        STA_    H0120+1
        STA_    H0120+2
        JMP     H0072
H0317   CELL    H0C96
        CALL    STRG
        JMP     H013E
H0320   CELL    H0D0A           ; the input line (page INPG: at most 256 characters)
        LC      0
H0325   CALL    WH0
        LAB
        LMA
        CP      015
        JTZ     H033C
        CP      0177
        JTZ     RUBOUT
        CALL    WH1
        LAL
        AD      1
        LLA
        LAC
        AD      1
        LCA
        JMP     H0325
H033C   XRA
        CPC
        JTZ     H0325
        RET
H0342   CALL    H0242           ; ** DISPLAY **
        JMP     H0075
H0348   CALL    H0168           ; ** = : set a piece **
        LDA_    H0A50
        LBA
        CELL    H0A0C
H0353   LAM
        CPB
        JTZ     H035C
        LAL
        SU      1
        LLA
        CP      LO(H09FC)
        JFZ     H0353
H035C   LMI     0CCH
        LDA_    H0D0A+6
        LBA
        CELL    H0A8C
H0366   LAM
        CPB
        JTZ     H0372
        LAL
        SU      1
        LLA
        CP      LO(H0A85)-1
        JFZ     H0366
        JMP     H012C
H0372   LAL
        SU      LO(H0A85)
        AD      LO(H09FD)
        LLA
        LA      0CCH
        CPM
        JTZ     H0383
        LAL
        SU      1
        LLA
        LA      0CCH
        CPM
        JFZ     H012C
H0383   LCL
        LDA_    H0A51
        LLC
        LMA
        LDA_    H0D0A+7
        CP      4DH
        JTZ     H0072
        CP      015
        JTZ     H00D4
        JMP     H012C
.[8080] O command: O-O / O-O-O for the player (king+rook)
H03D1   LDA_    H09FD           ; ** O Command: O-O O-O-O **
        LBA
        ND      0FH
        LC      0FFH
        CP      3
        JTZ     H03D2
        LC      1
H03D2   LDA_    H0D0A+3
        CP      '-'
        LAB
        JFZ     H03D4
        LAC
        XR      0FFH            ; CMA / INR A
        AD      1
        LCA
        LAB
        ADC
H03D4   ADC
        ADC
        ADC
        LDA
        CELL    H09FF
        LE      18
        LAD
        CPM
        JTZ     H03D5
        LL      LO(H09FF+1)
        LE      19
        CPM
        JFZ     H012C
H03D5   LAE
        STA_    H0A4D
        LAB
        ADC
        STA_    H0A4E
        LAB                     ; PUSH B
        STA_    TMPB
        LAC
        STA_    TMPC
        CALL    H086D
        LDA_    TMPB            ; POP B
        LBA
        LDA_    TMPC
        LCA
        LA      16
        STA_    H0A4D
        LAB
        ADC
        ADC
        STA_    H0A4E
        STA_    H0A51
        CALL    H086D
        JMP     H00D4
.[8080] MVTXT: best move into 'MC : FF-TT'
MVTXT   LDA_    H0A50           ; ** move to text **
        CELL    H0C10+0BH
        CALL    HEXSQ
        LMI     '-'
        LAL
        AD      1
        LDA
        LDA_    H0A51
        LH      HI(H0C10)
        LLD
. HEXSQ: square A as two characters, row and column, into the text at H:L (the move text of MVTXT).
HEXSQ   LBA
        SRC
        SRC
        SRC
        SRC
        CALL    HEXD
        LAB
. HEXD: the low four bits of A as a digit into the text at H:L; H:L moves on. (MicroChess squares use the
. digits 0-7 only.)
HEXD    ND      0FH
        AD      '0'
        LMA
        LAL
        AD      1
        LLA
        RET
.------------------------------------------------------------------------------------------------
.[R] GO: book, then STATE C and STATE 4 passes (6502 GO)
.------------------------------------------------------------------------------------------------
H047D   CALL    INVSET          ;[8008 speed] INV from the board GO starts with
        LH      CPG             ; ** GO **
        LL      LO(H0A7F)
        LEM
        LL      LO(H0A7F+1)
        LDM                     ; D:E = the book pointer
        LAD
        ORE
        JTZ     NOOPEN
        LL      LO(H0A82)
        LAM
        ORA
        JFZ     ENDBK
        LL      LO(H0A4E)
        LBM
        LHD
        LLE
        LAM
        CPB
        JFZ     ENDBK
        LAE                     ; INX H (the book is on one page)
        AD      1
        LLA
        LBM                     ; the piece
        AD      1
        LLA
        LCM                     ; the square
        AD      1
        LEA
        LH      CPG
        LL      LO(H0A4F)
        LMB
        LL      LO(H0A51)
        LMC
        LL      LO(H0A7F)
        LME
        LHD
        LLE
        LAM
        CP      99H
        JFZ     MV2
ENDBK   LH      CPG
        LL      LO(H0A7F)
        LMI     0
        LL      LO(H0A7F+1)
        LMA
NOOPEN  LA      0CH
        LH      CPG
        LL      LO(H0A54)
        LMA
        LL      LO(H0A50)
        LMA
        LC      14H
        SCALL    GNMX
        LA      4
        STA_    H0A54
        SCALL    GNMZ
        LDA_    H0A50
        CP      0FH
        JTC     MATE
MV2     LDA_    H0A4F
        LL      LO(H0A4D)
        LMA
        AD      LO(H09ED)
        LLA
        LAM
        LL      LO(H0A50)
        LMA
        LL      LO(H0A51)
        LAM
        LL      LO(H0A4E)
        LMA
        CALL    H086D
        LDA_    H0A4F
        ORA
        RFZ
        LL      LO(H0A50)
        LBM
        LL      LO(H0A51)
        LAM
        SUB
        CP      0FEH
        RFZ
        LA      2
        STA_    H0A4D
        LL      LO(H0A4E)
        LMA
        CALL    H086D
        LA      1
        STA_    H0A78
        RET
.[R] MATE: no move worth 0FH: resign (6502 MATE)
MATE    LA      0FFH
        LH      CPG
        LL      LO(H0A4F)
        LMA
        LL      LO(H0A50)
        LMA
        LL      LO(H0A51)
        LMA
        RET
.[R] STRATGY: weighted counts (6502 STRATGY, same sums); in the frame of JANUS (via ON4)
STRATG  LA      80H             ; ** STRATGY **
        LH      CPG
        LL      LO(H0A6A)
        ADM
        LL      LO(H0A6B)
        ACM
        LL      LO(H0A6C)
        ACM
        LL      LO(H0A60)
        ACM
        LL      LO(H0A5E)
        ACM
        LL      LO(H0A6F)
        SUM
        LL      LO(H0A70)
        SBM
        LL      LO(H0A61)
        SBM
        LL      LO(H0A5F)
        SBM
        LL      LO(H0A5D)
        SBM
        LL      LO(H0A6E)
        SBM
        LL      LO(H0A62)
        SBM
        JFC     POS
        XRA
POS     SRC                     ; ORA A / RAR: a logical shift right
        ND      07FH
        AD      40H
        LL      LO(H0A6B)
        ACM
        LL      LO(H0A6C)
        ACM
        LL      LO(H0A63)
        SUM
        SRC                     ; ORA A / RAR
        ND      07FH
        AD      90H
        LL      LO(H0A5C)
        ACM
        ACM
        ACM
        ACM
        LL      LO(H0A60)
        ACM
        LL      LO(H0A63)
        SUM
        SBM
        LL      LO(H0A64)
        SBM
        SBM
        LL      LO(H0A5F)
        SBM
        LBA
        LL      LO(H0A4E)
        LAM
        CP      33H
        JTZ     POSN
        CP      34H
        JTZ     POSN
        CP      22H
        JTZ     POSN
        CP      25H
        JTZ     POSN
        LL      LO(H0A4D)
        LAM
        ORA
        JTZ     NOPOSN
        AD      LO(H09ED)
        LLA
        LAM
        CP      10H
        JFC     NOPOSN
POSN    LAB                     ; INR B / INR B
        AD      2
        LBA
NOPOSN  JMP     CKMATE
.------------------------------------------------------------------------------------------------
. H05AF: SETW to BOARD; H05C3: REVERSE (77H - square for all 32 slots, the halves swapped)
.------------------------------------------------------------------------------------------------
H05AF   LH      CPG
        LE      0
H05B7   LA      LO(H0A0D)
        ADE
        LLA
        LBM
        LA      LO(H09ED)
        ADE
        LLA
        LMB
        LAE
        AD      1
        LEA
        CP      20H
        JFZ     H05B7
        RET
H05C0   CALL    H05AF
. H05C3 (REVERSE in the 6502 MicroChess): turn the board for the other side. Every piece's square becomes
. 77H minus itself, and the two sides' piece lists change places, since MicroChess always generates the
. moves of the side kept in the first list.
H05C3   LH      CPG
        LE      LO(H09ED)
        LC      10H
H05CB   LLE
        LA      77H
        SUM
        LBA
        LAE
        AD      10H
        LLA
        LA      77H
        SUM
        LMB
        LLE
        LMA
        LAE
        AD      1
        LEA
        LAC
        SU      1
        LCA
        JFZ     H05CB
        JMP     RVINV           ;[8008 speed] INV follows the board
.------------------------------------------------------------------------------------------------
.[R] JANUS/COUNTS: what follows each move (6502 JANUS). A soft-stack routine: ON4, TREE,
.    STRATGY and CKMATE run in its frame and return through SRET.
.------------------------------------------------------------------------------------------------
JANUS
        LH      CPG
        LL      LO(H0A54)
        LAM
        ORA
        JTS     NOCNT
        CP      7
        JFZ     COUNTS
        LL      LO(H0A75)
        LAM
        AD      1
        LMA
        JMP     SRET
COUNTS  LCA
        LL      LO(H0A4D)
        LAM
        ORA
        JTZ     OVER
        LAC
        CP      8
        JFZ     OVER
        LL      LO(H0A65)
        LBM
        LL      LO(H0A4D)
        LAM
        CPB
        JTZ     SRET
OVER    LA      LO(H0A62)       ; H0A62 + STATE: INR M
        ADC
        LDA
        LLA
        LAM
        AD      1
        LMA
        LL      LO(H0A4D)
        LAM
        CP      1
        JFZ     NOQ
        LLD
        LAM
        AD      1
        LMA
NOQ     LL      LO(H0A52)
        LAM
        ORA
        JTZ     NOCAP
        LL      LO(H0A4E)
        LBM
        LL      LO(H0A0C)
ELOOP   LAM
        CPB
        JTZ     FOUN
        LAL
        SU      1
        LLA
        CP      LO(H09FD)-1
        JFZ     ELOOP
FOUN    LAL
        SU      LO(H09FD)
        LEA                     ; E: the captured piece (0-15)
        AD      LO(H0A3D)
        LLA
        LAM                     ; its POINTS
        LDA
        LA      LO(H0A63)
        ADC
        LLA
        LAD
        CPM
        JTC     LESS
        LMA
        LAL
        AD      2
        LLA
        LME
        LAD
LESS    LDA
        LA      LO(H0A64)
        ADC
        LLA
        LAD
        ADM
        LMA
NOCAP   LAC
        CP      4
        JTZ     ON4
        JTC     TREE
        JMP     SRET
.[R] NOCOUNT: king capture test for CHKCHK (6502)
NOCNT   CP      0F9H
        JFZ     TREE
        LL      LO(H09FD)
        LBM
        LL      LO(H0A4E)
        LAM
        CPB
        JFZ     SRET
        XRA
        LL      LO(H0A53)
        LMA
        JMP     SRET
.[R] ON4: replies and continuation (6502 ON4)
ON4     LH      CPG             ; ** ON4 **
        LL      LO(H0A67)
        LAM
        LL      LO(H0A5C)
        LMA
        XRA
        LL      LO(H0A54)
        LMA
        CALL    H086D
        CALL    H05C3
        SCALL    GNMZ
        CALL    H05C3
ON4B    LA      08H             ; S command: 0 or 8 (the operand byte is H071E)
        ORA
        JTZ     ON4C
        STA_    H0A54
        SCALL    GNM
ON4C    CALL    UMOVE
        JMP     STRATG
H071E   EQU     ON4B+1
.------------------------------------------------------------------------------------------------
.[R] GNMZ/GNMX/GNM: all moves of one side (6502 GNM); a soft-stack routine
.------------------------------------------------------------------------------------------------
GNMZ    LC      10H             ; ** GNM **
GNMX
        XRA
        LH      CPG
        LL      LO(H0A5D)
CLEAR   LMA
        LAL
        AD      1
        LLA
        LAC
        SU      1
        LCA
        LA      0
        JFS     CLEAR
        JMP     GNM1
GNM
GNM1    LA      10H
        STA_    H0A4D
NEWP    LH      CPG
        LL      LO(H0A4D)
        LAM
        SU      1
        LMA
        JTS     SRET
        CALL    RESET
        LA      8
        STA_    H0A55
        LL      LO(H0A4D)
        LAM
        CP      8
        JFC     PAWN
        CP      6
        JFC     KNIGHT
        CP      4
        JFC     BISHOP
        CP      1
        JTZ     QUEEN
        JFC     ROOK
KING    SCALL    SNGMV
        JFZ     KING
        JMP     NEWP
QUEEN   SCALL    LINE
        JFZ     QUEEN
        JMP     NEWP
ROOK    LA      4
        STA_    H0A55
AGNR    SCALL    LINE
        JFZ     AGNR
        JMP     NEWP
BISHOP  SCALL    LINE
        LDA_    H0A55
        CP      4
        JFZ     BISHOP
        JMP     NEWP
KNIGHT  LA      10H
        STA_    H0A55
AGNN    SCALL    SNGMV
        LDA_    H0A55
        CP      8
        JFZ     AGNN
        JMP     NEWP
.[R] PAWN: captures, step, double step (6502 PAWN); in GNM's frame
PAWN    LA      6
        STA_    H0A55
P1      CALL    CMOVE
        JTS     P2
        LDA_    H0A52
        ORA
        SCFZ    JANUS
P2      CALL    RESET
        LH      CPG
        LL      LO(H0A55)
        LAM
        SU      1
        LMA
        CP      5
        JTZ     P1
P3      CALL    CMOVE
        JTS     NEWP
        LDA_    H0A52
        ORA
        JFZ     NEWP
        SCALL    JANUS
        LDA_    H0A4E
        ND      0F0H
        CP      20H
        JTZ     P3
        JMP     NEWP
.[R] SNGMV: one-step moves for K, N (6502 SNGMV); a soft-stack routine
SNGMV
        CALL    CMOVE
        JTS     ILL1
        SCALL    JANUS
ILL1    CALL    RESET
        LH      CPG
        LL      LO(H0A55)
        LAM
        SU      1
        LMA
        JMP     SRET
.[R] LINE: sliding moves for Q, R, B (6502 LINE); a soft-stack routine
LINE
LINE1   CALL    CMOVE
        JFC     OVL
        LDA_    H0A52
        ORA
        JTZ     LINE1
        JMP     ILL
OVL     JTS     ILL
        LDA_    H0A52
        PSHA
        SCALL    JANUS
        POPA
        ORA
        JTZ     LINE1
ILL     CALL    RESET
        LH      CPG
        LL      LO(H0A55)
        LAM
        SU      1
        LMA
        JMP     SRET
.[R] TREE: capture exchanges (6502 TREE); in JANUS's frame
TREE    LH      CPG             ; ** TREE **
        LL      LO(H0A52)
        LAM
        ORA
        JTZ     SRET
        LL      LO(H0A4E)
        LBM
        LL      LO(H0A04)
        LE      7
LOOPX   LAM
        CPB
        JTZ     FOUNX
        LAL
        SU      1
        LLA
        LAE
        SU      1
        LEA
        JTZ     SRET
        JMP     LOOPX
FOUNX   LA      LO(H0A3D)
        ADE
        LLA
        LBM                     ; B: the piece's POINTS
        LL      LO(H0A54)
        LAM
        LEA
        AD      LO(H0A61)       ; H0A61 + STATE (signed: the page offset wraps as DAD D did)
        LLA
        LAB
        CPM
        JTC     NOMAX
        LMA
NOMAX   LL      LO(H0A54)
        LAM
        SU      1
        LMA
TREE2   LA      0FBH            ; S command: FF or FB (the operand byte is H0861)
        CPM
        SCFZ    GENRM
        LH      CPG
        LL      LO(H0A54)
        LAM
        AD      1
        LMA
        JMP     SRET
H0861   EQU     TREE2+1
.[R] CKMATE/RETV/PUSH: value, keep best (6502 CKMATE); in JANUS's frame
CKMATE  LH      CPG             ; ** CKMATE **
        LL      LO(H0A63)
        LAM
        LL      LO(H0A3D)
        CPM
        JFZ     NOCHEK
        XRA
        JMP     RETV
NOCHEK  LL      LO(H0A62)
        LAM
        ORA
        JFZ     NOCH1
        LL      LO(H0A6D)
        LAM
        ORA
        JFZ     NOCH1
        LA      0FFH
        JMP     RETV
NOCH1   LAB
RETV    LB      4
        LH      CPG
        LL      LO(H0A54)
        LMB
        LL      LO(H0A50)
        CPM
        JTC     SRET
        JTZ     SRET
        LMA
        LL      LO(H0A4D)
        LAM
        LL      LO(H0A4F)
        LMA
        LL      LO(H0A4E)
        LAM
        LL      LO(H0A51)
        LMA
        JMP     SRET
.------------------------------------------------------------------------------------------------
. H086D (MOVE): make the move PIECE -> SQUARE; push (captured slot, from, to, MOVEN, PIECE) on the
. second stack (page SS2, index H0A59). The 8080 moved SP there; here 8-bit offsets on two pages.
.------------------------------------------------------------------------------------------------
H086D   LH      CPG
        LL      LO(H0A4E)
        LBM                     ; B: the new square
        LH      INVPG           ;[8008 speed] the slot on it from INV (the 1979 code scanned BOARD;
        LLB                     ; none: the byte below BOARD, as at the end of that scan)
        LLM
        LH      CPG
H088A   LMI     0CCH            ; the captured slot (or the byte below BOARD, as in 1979)
        LDL
        LL      LO(H0A4D)
        LAM
        LEA                     ; E: PIECE
        AD      LO(H09ED)
        LLA
        LCM                     ; C: the old square
        LMB
        LH      INVPG           ;[8008 speed] INV: the old square empty, the new one the piece's (A = its slot)
        LLC
        LM      LO(H09EC)
        LLB
        LMA
        LH      CPG
        LL      LO(H0A59)
        LAM
        LH      SS2
        LLA
        LMD
        LAL
        AD      1
        LLA
        LMC
        LAL
        AD      1
        LLA
        LMB
        LAL
        AD      1
        LLA
        LME
        LAL
        AD      1
        LDA                     ; D: the index of the fifth byte
        LH      CPG
        LL      LO(H0A55)
        LAM
        LH      SS2
        LLD
        LMA
        LAD
        AD      1
        LH      CPG
        LL      LO(H0A59)
        LMA
        RET
.------------------------------------------------------------------------------------------------
.[R] CMOVE+CHKCHK: next square, legality (6502, J. Butterfield). CHKCHK recurses through GNM:
.    there CMOVE's return address goes to the soft stack.
.------------------------------------------------------------------------------------------------
CMOVE   LH      CPG             ; ** CMOVE **
        LL      LO(H0A55)
        LAM
        AD      LO(H0A2C)
        LLA
        LBM                     ; B: MOVEX[MOVEN]
        LL      LO(H0A4E)
        LAM
        ADB
        LMA
        ND      88H
        JFZ     ILLEGL
        LBM                     ; B: the square
        LH      INVPG           ;[8008 speed] the slot on it from INV, not a scan of BOARD (the 2200:
        LLB                     ; up to 32 steps of 59 states)
        LLM
        LH      CPG
        LAL
        CP      LO(H09EC)
        JFZ     CMFND
        XRA                     ; CMNO
        JMP     SPX
CMFND   LAL
        SU      LO(H09ED)
        CP      10H
        JTC     ILLEGL
        LA      1
SPX     LH      CPG
        LL      LO(H0A52)
        LMA
        LL      LO(H0A54)
        LAM
        ORA
        JTS     RETL
        CP      8
        JFC     RETL
.                               ; ** CHKCHK ** [8008] CMOVE's return address stays on the 8008's stack
        LDA_    H0A52
        PSHA
        LDA_    H0A54
        PSHA
        LA      0F9H
        STA_    H0A54
        LL      LO(H0A53)
        LMA
        CALL    H086D
        CALL    H05C3
        SCALL    GNM
        CALL    RUM
        POPA
        STA_    H0A54
        POPA
        STA_    H0A52
        LL      LO(H0A53)
        LAM
        ORA
        JTS     RETLS
        LA      0               ; MVI A,0FFH / ORA A / STC: A = FF, S and C set, Z clear
        SU      1
        RET
RETLS   XRA
        RET
RETL    XRA
        RET
ILLEGL  XRA                     ; A = FF, S set, C clear
        LH      CPG
        LL      LO(H0A52)
        LMA
        LA      0FFH
        ORA
        RET
.[R] RESET: piece back to its square (6502 RESET)
RESET   LH      CPG             ; ** RESET **
        LL      LO(H0A4D)
        LAM
        AD      LO(H09ED)
        LLA
        LAM
        LL      LO(H0A4E)
        LMA
        RET
.[R] GENRM/RUM/UMOVE: unmake from the second stack (6502). GENRM is a soft-stack routine; its
.    fall-through into RUM became a CALL (RUM is also called from CHKCHK on the PC stack).
GENRM
        CALL    H086D
        CALL    H05C3
        SCALL    GNM
        CALL    RUM
        JMP     SRET
. RUM (6502 MicroChess): turn the board back (REVERSE) and take the move back (UMOVE).
RUM     CALL    H05C3
UMOVE   LH      CPG             ; ** UMOVE **
        LL      LO(H0A59)
        LAM
        SU      5
        LMA
        LH      SS2
        LLA
        LDM                     ; D: the captured slot's offset
        LAL
        AD      1
        LLA
        LCM                     ; C: the old square
        LAL
        AD      1
        LLA
        LBM                     ; B: the new square
        LAL
        AD      1
        LLA
        LEM                     ; E: PIECE
        LAL
        AD      1
        LLA
        LAM                     ; MOVEN
        LH      CPG
        LL      LO(H0A55)
        LMA
        LL      LO(H0A4D)
        LME
        LAE
        AD      LO(H09ED)
        LLA
        LMC
        LLD
        LMB
        LL      LO(H0A4E)
        LMB
        LH      INVPG           ;[8008 speed] INV: the new square back to the captured slot (or none),
        LLB                     ; the old square the piece's (A = its slot)
        LMD
        LLC
        LMA
        RET
.[8080] CHKTST: CHECK! and CHECKMATE - I WIN
CHKTST  CALL    INVSET          ;[8008 speed] INV from the board as the player left it
        XRA                     ; ** check, mate? **
        STA_    H0A74
        LA      0F9H
        STA_    H0A54
        LL      LO(H0A53)
        LMA
        SCALL    GNM
        LDA_    H0A53
        ORA
        JFZ     CHKT2
        AD      1
        STA_    H0A74
        CALL    H05C3
        XRA
        STA_    H0A75
        LA      7
        STA_    H0A54
        SCALL    GNM
        CALL    H05C3
        LDA_    H0A75
        ORA
        JFZ     CHKT2
        SU      1
        STA_    H0A81
CHKT2   LA      4
        STA_    H0A54
        RET
. WH0: a key into B (the 1979 routine at H09C9: CALL 0C20H, then upper case); H:L kept
WH0     CALL    KEYIN           ;[8008] (KEYIN keeps H:L)
        ND      07FH
        CP      07FH
        JTZ     WH0END
        CP      60H
        JTC     WH0END
        SU      20H
WH0END  LBA
        RET
RUBOUT  LAC
        CP      0
        JTZ     H0325
        SU      1
        LCA
        LAL
        SU      1
        LLA
        LA      07FH
        CALL    WH1
        JMP     H0325
. [8008] SRET: the soft stack's top address into TRAMP (JMP lo hi in RAM), then there; loads only:
. A and the flags kept, B and H:L changed (ed1976.inc)
SRET    LH      HI(SSP)
        LL      LO(SSP)
        LLM
        LH      DECTPG
        LBM                     ; B: SSP - 1
        LH      HI(SSP)
        LL      LO(SSP)
        LMB
        LLB
        LH      SSLO
        LBM
        LH      HI(TRAMP)
        LL      LO(TRAMP)+1
        LMB
        LH      HI(SSP)
        LL      LO(SSP)
        LLM
        LH      SSHI
        LBM
        LH      HI(TRAMP)
        LL      LO(TRAMP)+2
        LMB
        JMP     TRAMP
. [8008 speed] INV: for each square (the page's offset) the BOARD slot on it as an offset on CPAGE, or
. LO(H09EC) for none. CMOVE and MOVE read it in place of the 1979 scan of BOARD; MOVE, UMOVE and
. REVERSE keep it; GO, CHKTST and the harness entries build it from the board (INVSET).
INVSET  LH      INVPG           ; every square empty, then the pieces
        LL      0
IS1     LM      LO(H09EC)
        INL
        JFZ     IS1
        JMP     RVI2
RVINV   LE      LO(H09ED)       ; after REVERSE: the old squares (77H - the new ones) empty, then the pieces
RVI1    LH      CPG
        LLE
        LA      77H
        SUM
        LLA
        LH      INVPG
        LM      LO(H09EC)
        INE
        LAE
        CP      LO(H09ED)+32
        JFZ     RVI1
RVI2    LE      LO(H09ED)
RVI3    LH      CPG
        LLE
        LLM
        LH      INVPG
        LME
        INE
        LAE
        CP      LO(H09ED)+32
        JFZ     RVI3
        RET
. [8008] SINIT: the soft stack empty; the jump in RAM and the pointer tables (INCT: x + 1, DECT: x - 1)
SINIT   LH      HI(SSP)
        LL      LO(SSP)
        LMI     0
        LL      LO(TRAMP)
        LMI     44H             ; JMP
        LH      INCTPG
        LL      0
SI1     LAL
        AD      1
        LMA
        LH      DECTPG
        SU      2
        LMA
        LH      INCTPG
        INL
        JFZ     SI1
        RET
. Harness entries (gates): TGEN = the generator at STATE 4; TGO = GO with the book off
TINIT   CALL    SINIT
        CALL    INVSET          ;[8008 speed]
        LA      0
        STA_    H0A59
        RET
TGEN    CALL    TINIT
        LA      4
        STA_    H0A54
        SCALL    GNMZ
        RET
TGO     CALL    TINIT
        LA      0
        STA_    H0A7F
        STA_    H0A7F+1
        CALL    H047D
        RET
CODEEND EQU     *
.------------------------------------------------------------------------------------------------
. The MicroChess cells and tables on one page, in the 1979 order from 09DDH (offset 0)
.------------------------------------------------------------------------------------------------
        ALIGN   256
CPAGE   EQU     *
CPG     EQU     HI(CPAGE)
        DB      '34',0,0,0,0,0,0,0,0,0,0,0,0,0,0CCH
        DB      4,3,7,0,5,2,6,1,17H,10H,16H,11H,15H,12H,13H,14H
        DB      'tswpurvqg',60H,'faebc'
        DB      'd'
        DB      3,4,0,7,2,5,1,6,10H,17H,11H,16H,12H,15H,14H,13H
        DB      'stpwruqv',60H,'gafbedc'
        DB      0F0H,0FFH,1,10H,11H,0FH,0EFH,0F1H,0DFH,0E1H
        DB      0EEH,0F2H,12H,0EH,1FH,21H,0BH,0AH,6,6,4,4
        DB      4,4,2,2,2,2,2,2,2,2
        DB      0EEH,0EEH,0FH,14H       ; H0A4D-H0A50
        DB      34H,0,0,4               ; H0A51-H0A54
        DB      0,0                     ; H0A55
        DB      0,0                     ; H0A57 (the 8080's saved SP: not used)
        DB      0,0                     ; H0A59: the second stack's index (one byte)
        DB      0CDH,0,0,0,0,0,0,15H,0,0,0,0
        DB      0,0,0,16H,0,0,0,14H,0,0,0,0,0
        DB      0,0,0,10H,0             ; H0A74-H0A78
        DW      H0B01,H0B37,H0A95,H0ACB ; H0A79, H0A7B, H0A7D, H0A7F
        DB      0,1,'W','B'             ; H0A81-H0A84
        DB      'KQRRBBN'               ; H0A85
        DB      'NPPPPPPPP'             ; H0A8C
        DB      0EEH,01FH               ; H0A95
CPEND   EQU     *
TMPB    EQU     CPAGE+0C1H              ;[2200] PUSH B / POP B of the O command
TMPC    EQU     CPAGE+0C2H
        ASSERT  CPEND-CPAGE = 0A97H-09DDH,"the 1979 cell block, byte for byte"
. The 1979 names of the cells (address - 09DDH on CPAGE)
H09EC   EQU     CPAGE+09ECH-09DDH
H09ED   EQU     CPAGE+09EDH-09DDH
H09FC   EQU     CPAGE+09FCH-09DDH
H09FD   EQU     CPAGE+09FDH-09DDH
H09FF   EQU     CPAGE+09FFH-09DDH
H0A04   EQU     CPAGE+0A04H-09DDH
H0A0C   EQU     CPAGE+0A0CH-09DDH
H0A0D   EQU     CPAGE+0A0DH-09DDH
H0A2C   EQU     CPAGE+0A2CH-09DDH
H0A3D   EQU     CPAGE+0A3DH-09DDH
H0A4D   EQU     CPAGE+0A4DH-09DDH
H0A4E   EQU     CPAGE+0A4EH-09DDH
H0A4F   EQU     CPAGE+0A4FH-09DDH
H0A50   EQU     CPAGE+0A50H-09DDH
H0A51   EQU     CPAGE+0A51H-09DDH
H0A52   EQU     CPAGE+0A52H-09DDH
H0A53   EQU     CPAGE+0A53H-09DDH
H0A54   EQU     CPAGE+0A54H-09DDH
H0A55   EQU     CPAGE+0A55H-09DDH
H0A59   EQU     CPAGE+0A59H-09DDH
H0A5C   EQU     CPAGE+0A5CH-09DDH
H0A5D   EQU     CPAGE+0A5DH-09DDH
H0A5E   EQU     CPAGE+0A5EH-09DDH
H0A5F   EQU     CPAGE+0A5FH-09DDH
H0A60   EQU     CPAGE+0A60H-09DDH
H0A61   EQU     CPAGE+0A61H-09DDH
H0A62   EQU     CPAGE+0A62H-09DDH
H0A63   EQU     CPAGE+0A63H-09DDH
H0A64   EQU     CPAGE+0A64H-09DDH
H0A65   EQU     CPAGE+0A65H-09DDH
H0A67   EQU     CPAGE+0A67H-09DDH
H0A6A   EQU     CPAGE+0A6AH-09DDH
H0A6B   EQU     CPAGE+0A6BH-09DDH
H0A6C   EQU     CPAGE+0A6CH-09DDH
H0A6D   EQU     CPAGE+0A6DH-09DDH
H0A6E   EQU     CPAGE+0A6EH-09DDH
H0A6F   EQU     CPAGE+0A6FH-09DDH
H0A70   EQU     CPAGE+0A70H-09DDH
H0A74   EQU     CPAGE+0A74H-09DDH
H0A75   EQU     CPAGE+0A75H-09DDH
H0A76   EQU     CPAGE+0A76H-09DDH
H0A77   EQU     CPAGE+0A77H-09DDH
H0A78   EQU     CPAGE+0A78H-09DDH
H0A79   EQU     CPAGE+0A79H-09DDH
H0A7B   EQU     CPAGE+0A7BH-09DDH
H0A7D   EQU     CPAGE+0A7DH-09DDH
H0A7F   EQU     CPAGE+0A7FH-09DDH
H0A81   EQU     CPAGE+0A81H-09DDH
H0A82   EQU     CPAGE+0A82H-09DDH
H0A83   EQU     CPAGE+0A83H-09DDH
H0A84   EQU     CPAGE+0A84H-09DDH
H0A85   EQU     CPAGE+0A85H-09DDH
H0A8C   EQU     CPAGE+0A8CH-09DDH
H0A95   EQU     CPAGE+0A95H-09DDH
.------------------------------------------------------------------------------------------------
. Book and texts (the book on one page: its pointer moves in L only)
.------------------------------------------------------------------------------------------------
        ALIGN   256
.[R] book: the published MicroChess opening (Giuoco Piano), stored forward; EE = new game
H0ACB   DB      0EEH,0FH,33H,43H,06H,22H,55H,04H,35H
        DB      45H,0DH,25H,52H,0EH,34H,34H,0DH,34H
        DB      36H,07H,25H,33H,00H,01H,25H,0BH,25H,99H
H0B01   EQU     *               ; (two empty 1979 tables; their pointers are only set)
H0B37   EQU     *
        ASSERT  HI(H0ACB) = HI(*-1),"the book on one page"
H0C10   DB      'CMD: ',13
        DB      'MC : 14-34'
H0C20   DB      '  ',13
        ASSERT  HI(H0C10) = HI(H0C20+2),"the move text on one page (MVTXT moves L only)"
H0B6D   DB      0CH,'MicroChess          (C) 1977.',13
H0B93   DB      'By P. Jennings & T. O',27H,'Brien.',13
H0BB9   DB      '------------------------------',13
TXCOPY  DB      'Copyright 1976 Peter Jennings',13   ;[8008] the dialogue: 32 columns
TXCOP2  DB      'benlo.com (MIT licence)',13
TXPORT  DB      'Micral N port of CHESS8080 1976.',13
H0BDF   DB      'Which mode ? (S,B,N) ',13
H0BF5   DB      'Do you want WHITE ? (Y,N) ',13
H0C23   DB      'Input error.',13
H0C30   DB      'CHECKMATE - YOU WIN!!!',13
H0C47   DB      'Play again ? (Y,N) ',13
H0C5B   DB      'Thanks for the game. MicroChess.',13
H0C7E   DB      'You resigned - I WIN!!!',13
H0C96   DB      '  CHECKMATE - I WIN!!!!',13
H0CAE   DB      ' CHECK!',13
H0CB6   DB      '+------ MicroChess -------+',13
H0CD2   DB      '!                         !',13
H0CEE   DB      '+------ Challenger -------+',13
LOADEND EQU     *
.------------------------------------------------------------------------------------------------
. Work pages (not on the tape)
.------------------------------------------------------------------------------------------------
        ALIGN   256
SS2PG   DS      256             ; the second stack (MOVE / UMOVE)
SSHIPG  DS      256             ; the soft stack: high bytes
SSLOPG  DS      256             ; low bytes and pushed bytes
INCTP   DS      256             ;[8008] x + 1 (SINIT)
INVPGA  DS      256             ;[8008 speed] the square -> slot table (INVSET)
DECTP   DS      256             ;[8008] x - 1 (SINIT)
H0D0A   DS      256             ; ** INPUT BUFFER **
CONPGA  DS      256             ; console cells
SVPAGE  DS      256             ;[8008] SAVEALL's page (micral.inc)
SCRN    DS      4*256           ;[8008] the screen: 16 rows of 64, read by the display card
RAMEND  EQU     *
SS2     EQU     HI(SS2PG)
SSHI    EQU     HI(SSHIPG)
SSLO    EQU     HI(SSLOPG)
SSBASE  EQU     0               ; the soft stack's first index
CONPG   EQU     HI(CONPGA)
CONB    EQU     CONPGA          ; the console cells (micral.inc) at the start of their page
SVPG    EQU     HI(SVPAGE)
INCTPG  EQU     HI(INCTP)
INVPG   EQU     HI(INVPGA)
DECTPG  EQU     HI(DECTP)
SSP     EQU     CONPGA+40H      ;[8008] the soft stack's index
TRAMP   EQU     CONPGA+41H      ;[8008] SRET's jump: JMP lo hi
TIMER   EQU     CONPGA+44H      ;[8008] (the clock's count: not used by this edition)
        ASSERT  RAMEND <= 4000H,"16K"
