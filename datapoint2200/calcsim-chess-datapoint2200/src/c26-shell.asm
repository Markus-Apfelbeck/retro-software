. ================================================================================================
. CalcSim Chess Datapoint 2200: chess for the Datapoint 2200 Version II, derived from MicroChess (2026).
. A port of CalcSim Chess Poly-88 (CHESS51 completed 2026-12-01: legal chess, alpha-beta search with
. iterative deepening, quiescence, check extension, futility pruning, MVV-LVA and killer move
. ordering, piece-square evaluation, an opening book), routine by routine, keeping its algorithm.
. Not a 1970s original.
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
. Labels are the 8080 edition's. Work cells: one page (VPG) holds the position block (PLIST,
. STM, CASTL, EPSQ, HMC, SCORE) and the VARS cells in the 8080 order, so a cell is an 8-bit
. offset there. Port limits (PORTING.md): a game of 255 plies (8080: 400), 384 move entries
. with the search's limit at 320 (8080: 640), the time base the 2200's 1 ms interrupt counted
. down to the Poly-88's 60 Hz ticks.
. ================================================================================================
.------------------------------------------------------------------------------------------------
. Soft stack for words (PUSH/POP H, D, B and PSW of the 8080): the value crosses to the BETA set
. on the PC stack (Version II PUSH/POP move H:L), so the ALPHA registers and flags are kept.
.------------------------------------------------------------------------------------------------
SPUSH   DI                      ; PUSH H
        PUSH
        BETA
        POP
        LAH
        LDL
        LH      SSHI
        LLE
        LMA
        LH      SSLO
        LMD
        LAE
        AD      1
        LEA
        ALPHA
        EI
        RET
SPOP    DI                      ; POP H
        BETA
        LAE
        SU      1
        LEA
        LLA
        LH      SSLO
        LDM
        LH      SSHI
        LHM
        LLD
        PUSH
        ALPHA
        POP
        EI
        RET
SPSHD                          ; PUSH D
        PUSH
        LHD
        LLE
        CALL    SPUSH
        POP
        RET
SPOPD                          ; POP D
        PUSH
        CALL    SPOP
        LDH
        LEL
        POP
        RET
SPSHB                          ; PUSH B
        PUSH
        LHB
        LLC
        CALL    SPUSH
        POP
        RET
SPOPB                          ; POP B
        PUSH
        CALL    SPOP
        LBH
        LCL
        POP
        RET
SPSHA                          ; PUSH PSW, for A (the flags are restored by the caller's test)
        PUSH
        LLA
        CALL    SPUSH
        POP
        RET
SPOPA                          ; POP PSW, for A (flags kept)
        PUSH
        CALL    SPOP
        LAL
        POP
        RET
.------------------------------------------------------------------------------------------------
. TICK: the 1 ms interrupt (location 0 holds DI, JMP TICK). The Poly-88 monitor counted TIMER at
. 60 Hz; here every 17, 17, 16 ms (50 ms = 3 ticks). BETA set: A, H:L (kept on the PC stack).
. Taking an interrupt leaves interrupts on, so a request held late could enter TICK again inside
. TICK, and the inner ALPHA left the outer TICK writing with the main program's registers (#3862):
. DI at location 0 shuts that out, and EI before RET opens it again after the return (RM p. 3-3).
.------------------------------------------------------------------------------------------------
TICK    BETA
        LAA                     ; the new set takes effect at the next instruction's cycle 0 T2: no H:L address here (#3831)
        PUSH
        LH      VPG
        LL      LO(TMS)
        LAM
        SU      1
        LMA
        JFZ     TCX
        LL      LO(TPH)
        LAM
        SU      1
        JFS     TC1
        LA      2
TC1     LMA
        CP      0
        LA      17
        JFZ     TC2
        LA      16
TC2     LL      LO(TMS)
        LMA
        LL      LO(TIMER)
        LAM
        AD      1
        LMA
        LL      LO(TIMER)+1
        LAM
        AC      0
        LMA
TCX     POP
        ALPHA
        EI                      ; takes effect after the next instruction: the return comes first (#3862)
        RET
. CLKON: location 0 becomes DI, JMP TICK; interrupts on (DI/EI of the soft stack keep them on)
CLKON   LH      0
        LL      0
        LMI     020H           ; DI (#3862: TICK is not entered again while it runs)
        LL      1
        LMI     044H           ; JMP
        LL      2
        LMI     LO(TICK)
        LL      3
        LMI     HI(TICK)
        LH      VPG
        LL      LO(TMS)
        LMI     17
        LL      LO(TPH)
        LMI     2
        EI
        RET
.------------------------------------------------------------------------------------------------
.*** START (1979 H0000, CHANGED) ***
.------------------------------------------------------------------------------------------------
START   CALL    SINIT           ; LXI SP,STKTOP
        CALL    CLKON           ;[2200] the clock
        CALL    CINIT           ;[2200] the screen
        CALL    INITT           ;2026: tables
        LH      VPG
        LL      LO(AUTO)
        LMI     1
        LL      LO(MODE)        ; LXI H,900 / SHLD MODE: Blitz, 15 seconds
        LMI     LO(900)
        LL      LO(MODE)+1
        LMI     HI(900)
        CALL    CROUT
        CELL    H0B6D
        CALL    H01DA
        CELL    H0B93
        CALL    H01DA
        CELL    H0BB9
        CALL    H01DA
        CELL    TXCOPY          ;[2200] the licence line
        CALL    H01DA
        CELL    EDTXT1          ;2026: edition notice
        CALL    H01DA
        CELL    EDTXT2
        CALL    H01DA
        CELL    TXPORT          ;[2200] the port line
        CALL    H01DA
.*** H0018: new game (CHANGED) ***
H0018   CALL    CROUT
        CALL    NEWPOS          ;2026: start position
        CELL    H0BF5           ;Do you want WHITE ?
        CALL    STRG
        CALL    WH0
        CALL    WH1
        LAB
        CP      'Y'
        LA      0
        JTZ     HUMW
        LA      8
HUMW    STA_    HUMAN
H0072   CALL    CROUT
        CALL    H0242
.*** H0075: command loop (CHANGED: new commands) ***
H0075   CALL    SINIT           ; LXI SP,STKTOP
        CELL    H0C10           ;CMD:
        CALL    STRG
        CALL    H0320
        CALL    CROUT
        CALL    SETXM
        LDA_    INBUF
        OR      20H
        CP      'f'
        JFZ     H0075F
        LL      LO(INBUF+1)
        LAM
        CP      ' '
        JTZ     FENCMD          ;2026: F fen
H0075F  CALL    UPCASE          ;2026
        CALL    ISALG           ;2026: e2e4 ?
        JTZ     ALGMV
        LDA_    INBUF+1
        CP      015
        JFZ     H0075A          ;not a one-letter command
        LL      LO(INBUF)
        LAM
        CP      'G'
        JTZ     H00D7
        CP      'D'
        JTZ     H0342
        CP      'E'
        JTZ     H022C
        CP      'S'
        JTZ     H01E1
        CP      'R'
        JTZ     H0220
        CP      'A'
        JTZ     H02F1
        CP      'N'
        JTZ     H0305
        CP      'B'
        JTZ     TBACK           ;2026
        CP      'H'
        JTZ     HELP            ;2026
        JMP     H012C
H0075A  LDA_    INBUF+1
        CP      '-'
        JFZ     H0075B
        LL      LO(INBUF)
        LAM
        CP      'O'
        JTZ     H03D1           ;castling O-O / O-O-O
        CP      '0'
        JTZ     H03D1
H0075B  LDA_    INBUF
        CP      'P'
        JTZ     PERFC           ;2026
        CALL    MCPARS          ;2026: check the digits
        CALL    H0168           ;FF-TT (1979 squares)
        CELL    INBUF+5
        JMP     HUMV
.*** H00D7: G command, the computer moves (CHANGED) ***
H00D7   CALL    ENDCHK          ;2026: game already over?
        JFZ     H013E
        CALL    THINK           ;2026: completes H047D
        CALL    ELAPS
        SHLD_   RTIME,B
        CELL    RBEST
        CALL    GAMEMV
H0120   LDA_    AUTO
        ORA
        CFZ     H0242
        CALL    SHOWMV          ;MC : 14-34 (d2-d4) + search
        CALL    ENDCHK          ;mate, stalemate, draw?
        JFZ     H013E
        CALL    CHKME           ;check?
        JTZ     H0075
        CELL    H0CAE           ;CHECK!
        CALL    H01DA
        JMP     H0075
.*** H012C: input error (KEPT) ***
H012C   CELL    H0C23
        CALL    STRG
        CALL    CROUT
        JMP     H0075
.*** H0138/H013E: game over, play again (KEPT) ***
H0138   CELL    H0C30
        CALL    H01DA
H013E   CALL    CROUT
        CELL    H0C47
        CALL    STRG
        CALL    WH0
        CALL    WH1
        LAB
        CP      'Y'
        JFZ     H01C8
        CALL    CROUT
        JMP     H0018
.*** STRG: show text to 0DH (KEPT; INX H in 16 bits) ***
STRG    LAM
        CP      015
        RTZ
        LBA
        CALL    WH1
        INXH_
        JMP     STRG
.*** H0168: read FF-TT (CHANGED: board squares) ***
H0168   LDA_    INBUF           ; LHLD INBUF: the 1979 routine's L and H are B and C here
        LBA
        LL      LO(INBUF+1)
        LCM
        CALL    H0199
        LH      VPG
        LL      LO(XMASK)
        XRM
        LL      LO(PFROM)
        LMA
        LDA_    INBUF+3
        LBA
        LL      LO(INBUF+4)
        LCM
        CALL    H0199
        LH      VPG
        LL      LO(XMASK)
        XRM
        LL      LO(PTO)
        LMA
        RET
.*** H0199: two digits to a square (KEPT) ***
H0199   LAB
        ND      0FH
        SLC                     ; RAL x4 after ANI: a shift by four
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
.*** H01C8: end of game (KEPT) ***
H01C8   CALL    CROUT
        CALL    CROUT
        CELL    H0C5B
        CALL    H01DA
        CALL    WH0
        HALT                    ;[2200] JMP 0 (the Poly-88 monitor): the processor stops; RUN restarts
        JMP     START
.*** H01DA: text and new line (KEPT) ***
H01DA   CALL    STRG
        CALL    CROUT
        RET
.*** H01E1: S command, mode (CHANGED: time limits) ***
H01E1   CALL    CROUT
        CELL    H0BDF
        CALL    STRG
        CALL    WH0
        CALL    WH1
        LAB
        LH      HI(300)         ;Super blitz: 5 s
        LL      LO(300)
        CP      'S'
        JTZ     H0215
        LH      HI(900)         ;Blitz: 15 s
        LL      LO(900)
        CP      'B'
        JTZ     H0215
        LH      HI(2700)        ;Normal: 45 s
        LL      LO(2700)
        CP      'N'
        JFZ     H012C
H0215   SHLD_   MODE,B
        JMP     H0072
.*** H0220: R command, resign (KEPT) ***
H0220   CALL    CROUT
        CELL    H0C7E
        CALL    STRG
        JMP     H013E
.*** H022C: E command, exchange sides (CHANGED) ***
H022C   LDA_    HUMAN
        XR      8
        LMA
        JMP     H0072
.*** H0242: show the board (CHANGED: pieces, labels) ***
.[2200] in the board window (12 lines: borders, 8 ranks, two label lines); its leading new line
.       is not needed there
H0242   CALL    WINB
        CALL    SETXM
        LD      0               ;display square: row, column
        CELL    H0CB6           ;+------ MicroChess -------+
        CALL    H01DA
H0250   LB      21H
        CALL    WH1
        LB      20H
        CALL    WH1
H0265   LDA_    XMASK
        XRD
        LLA
        LH      BRDH
        LAM
        ORA
        JFZ     H02B8
        LAD
        ND      0FH
        LEA
        LAD
        ND      0F0H
        SRC
        SRC
        SRC
        SRC
        ADE
        SRC                     ; RAR (the carry is 0): bit 0 into the carry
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
        LB      20H             ;2026: row digit and rank
        CALL    WH1
        LAD
        SRC
        SRC
        SRC
        SRC
        ND      7
        AD      '0'
        LBA
        CALL    WH1
        LB      20H
        CALL    WH1
        LDA_    XMASK
        XRD
        SRC
        SRC
        SRC
        SRC
        ND      7
        AD      '1'
        LBA
        CALL    WH1
        CALL    CROUT
        LAD
        AD      8
        LDA
        JFS     H0250
        CELL    H0CEE           ;+------ Challenger -------+
        CALL    H01DA
        CELL    COLDIG          ;2026: column digits, files
        CALL    H01DA
        LD      0
H02A0   LB      20H
        CALL    WH1
        CALL    WH1
        LDA_    XMASK
        XRD
        ND      7
        AD      'a'
        LBA
        CALL    WH1
        LAD
        AD      1
        LDA
        CP      8
        JFZ     H02A0
        CALL    CROUT
        JMP     WIND            ;[2200] back to the dialogue window
H02B8   LCA                     ;a piece: colour, letter
        ND      8
        LB      'W'
        JTZ     H02DD
        LB      'B'
H02DD   CALL    WH1
        LAC
        ND      7
        AD      LO(PLET)
        LLA
        LH      TABPG
        LBM
        CALL    WH1
        JMP     H0291
.*** H02F1/H0305: A, N commands (CHANGED: a flag) ***
H02F1   LA      1
        STA_    AUTO
        JMP     H0072
H0305   XRA
        STA_    AUTO
        JMP     H0072
.*** H0320: read a line (CHANGED: raw keys, length) ***
H0320   CELL    INBUF
        LC      0
H0325   CALL    RAWKEY
        LAB
        LMA
        CP      015
        JTZ     H033C
        CP      07FH
        JTZ     RUBOUT
        LAC
        CP      100             ;2026: buffer limit
        JFC     H0325
        CALL    WH1
        INL_
        LAC
        AD      1
        LCA
        JMP     H0325
H033C   XRA
        CPC
        JTZ     H0325
        RET
RUBOUT  LAC
        CP      0
        JTZ     H0325
        SU      1
        LCA
        DCL_
        CALL    WH1             ;(B = 07FH: the 8080's MVI A,07FH was not printed, B was)
        JMP     H0325
.*** H0342: D command (KEPT) ***
H0342   CALL    H0242
        JMP     H0075
.*** H03D1: O command, castling (1979 TEMP; 2026) ***
H03D1   CALL    SETXM
        LDA_    STM
        ORA
        LA      E1
        JTZ     H03D2
        LA      E8
H03D2   STA_    PFROM
        LBA
        LDA_    INBUF+3
        CP      '-'
        JTZ     H03D3
        LAB                     ;O-O: king to the g file
        AD      2
        STA_    PTO
        CELL    INBUF+3
        JMP     HUMV
H03D3   LAB                     ;O-O-O: to the c file
        SU      2
        STA_    PTO
        CELL    INBUF+5
        JMP     HUMV
.*** WH1: show B (KEPT): io.inc ***
.*** WH0: key, upper case (KEPT; H:L kept: the monitor's 0C20H kept it) ***
WH0     PUSH
        CALL    KEYIN
        POP
        ND      07FH
        CP      07FH
        JTZ     WH0END
        CP      60H
        JTC     WH0END
        SU      20H
WH0END  LBA
        RET
.------------------------------------------------------------------------------------------------
.*** INITT: line-direction table, undo pointer ***
. DIRT[a-b+77H] = the step from square b towards a.
INITT   LH      DIRTH
        LL      0
        LB      0
IT1     LMB
        INL_
        JFZ     IT1
        LE      LO(DIRS)
        LC      8
IT2     LH      TABPG           ; LDAX D
        LLE
        LBM
        LH      DIRTH
        LL      77H
        LD      7               ; (the 8080 counted in MTMP)
IT3     LAL
        ADB
        LLA
        LMB
        LAD
        SU      1
        LDA
        JFZ     IT3
        INE_
        LAC
        SU      1
        LCA
        JFZ     IT2
        LH      VPG
        LL      LO(UNDOP)
        LMI     LO(UNDO)
        LL      LO(UNDOP)+1
        LMI     HI(UNDO)
        RET
.*** NEWPOS: start position (replaces 1979 H05AF) ***
NEWPOS  CALL    CLRPOS
        LD      LO(SETUP)       ; D: the table index (the 8080's D:E)
        LC      0
NP1     LH      TABPG
        LLD
        LBM
        INL_
        LEM
        INL_
        LDA
        CALL    PUTPC
        LAB
        OR      8
        LBA
        LAE
        XR      70H
        LEA
        LAC
        AD      16
        LCA
        CALL    PUTPC
        LAC
        SU      15
        LCA
        CP      16
        JFZ     NP1
        XRA
        LH      VPG
        LL      LO(STM)
        LMA
        LL      LO(HMC)
        LMA
        LL      LO(CASTL)
        LMI     0FH
        LL      LO(BOOKOK)
        LMI     1
. NEWGM: the game record starts at the current position: the score from scratch (CALCSC), no plies, the
. take-back list empty, the position kept for take-back (SNAPSV) and its key recorded (KEYREC).
NEWGM   CALL    CALCSC
        LH      VPG
        LL      LO(NPLY)
        LMI     0
        LL      LO(NPLY)+1
        LMA
        LL      LO(UNDOP)
        LMI     LO(UNDO)
        LL      LO(UNDOP)+1
        LMI     HI(UNDO)
        CALL    SNAPSV
        JMP     KEYREC
. PUTPC: piece B on square E as slot C (keeps B-E)
PUTPC   LH      BRDH
        LLE
        LMB
        LAL
        AD      8
        LLA
        LMC
        LH      PLISTH
        LLC
        LME
        RET
CLRPOS  LH      BRDH            ;[2200] the board's half page (0x88 squares and slots: 00H-7FH)
        LL      0
        LB      0
CP1     LMB
        INL_
        CP      80H
        JFZ     CP1
        LH      PLISTH
        LL      LO(PLIST)
CP2     LMI     0CCH
        INL_
        CP      LO(PLIST)+32
        JFZ     CP2
        LA      0CCH
        STA_    EPSQ
        RET
. CALCSC: SCORE from scratch (material + tables)
CALCSC  LH      VPG
        LL      LO(SCORE)
        LMI     0
        LL      LO(SCORE)+1
        LMA
        LC      0
CS1     LH      PLISTH
        LLC
        LAM
        CP      0CCH
        JTZ     CS2
        LBA
        LH      BRDH
        LLA
        LAM
        CALL    SCADD
CS2     LAC
        AD      1
        LCA
        CP      32
        JFZ     CS1
        RET
. SNAPSV/SNAPLD: keep or restore the game's start (the board page, the position block)
SNAPSV  LH      BRDH            ;[2200] the board (00H-7FH) to the board page's other half
        LL      0
SV1     LAM
        LBA
        LAL
        OR      80H
        LLA
        LMB
        ND      7FH
        AD      1
        LLA
        CP      80H
        JFZ     SV1
        LC      0               ; the position block to SNAP2
SV2     LH      PLISTH
        LLC
        LBM
        LH      SNAP2H
        LA      LO(SNAP2)
        ADC
        LLA
        LMB
        LAC
        AD      1
        LCA
        CP      POSLEN
        JFZ     SV2
        RET
. SNAPLD: the position SNAPSV kept, back: the board from the upper half of its page (rows the 0x88 board
. never uses), then the other cells from SNAP2. Take-back replays the game from this position.
SNAPLD  LH      BRDH
        LL      80H
SL1X    LAM
        LBA
        LAL
        ND      7FH
        LLA
        LMB
        OR      80H
        AD      1
        LLA
        JFZ     SL1X            ; (L passes from 0FFH to 0)
        LC      0
SL2X    LH      SNAP2H
        LA      LO(SNAP2)
        ADC
        LLA
        LBM
        LH      PLISTH
        LLC
        LMB
        LAC
        AD      1
        LCA
        CP      POSLEN
        JFZ     SL2X
        RET
. COPYC: C bytes from H:L to D:E (both pointers advanced; B changed)
COPYC   LBM
        XCHG_
        LMB
        XCHG_
        INXH_
        INXD_
        LAC
        SU      1
        LCA
        JFZ     COPYC
        RET
.*** POSKEY: a 16-bit key of the position (DE) ***
. used for the threefold repetition rule (game level)
POSKEY  LD      0
        LE      0
        LH      BRDH
        LL      0
PY1     LAL
        ND      88H
        JFZ     PY3
        LAM
        ORA
        JTZ     PY3
        LBA                     ; B: the piece
        LAE                     ; XCHG / DAD H: the key doubled, the carry out
        ADE
        LEA
        LAD
        ACD
        LDA
        JFC     PY2
        LAE                     ; INX H (bit 0 is 0 after the doubling)
        OR      1
        LEA
PY2     LAB                     ; XRA L / MOV L,A / MOV A,E / XRA H / MOV H,A
        XRE
        LEA
        LAL
        XRD
        LDA
PY3     INL_
        CP      78H
        JFZ     PY1
        LH      VPG
        LL      LO(STM)
        LAM
        XRE
        LEA
        LL      LO(CASTL)
        LAM
        XRD
        LDA
        LL      LO(EPSQ)
        LAM
        ADE
        LEA
        RET
. KEYREC: the key of position NPLY at GKEYS + 2*NPLY
KEYREC  CALL    POSKEY
        LDA_    NPLY
        LLA
        LH      0
        LAL                     ; DAD H
        ADL
        LLA
        LAH
        ACH
        LHA
        LAL
        AD      LO(GKEYS)
        LLA
        LAH
        AC      HI(GKEYS)
        LHA
        LME
        INXH_
        LMD
        RET
. REPCNT: A = earlier positions equal to this one
REPCNT  CALL    KEYREC          ; (D:E = this key; H:L at its high byte: the same key again)
        LDA_    NPLY
        LCA                     ; C: the count of earlier positions (the 8080's B:C)
        LB      0               ; B: equal ones (the 8080's MTMP)
        CELL    GKEYS
RC1     LAC
        ORA
        JTZ     RC3
        LAM
        CPE
        JFZ     RC2
        INL_                    ; (keys are word-aligned: no page crossing within one)
        LAM
        CPD
        JFZ     RC2B
        LAB
        AD      1
        LBA
        JMP     RC2B
RC2     INL_
RC2B    INXH_
        LAC
        SU      1
        LCA
        JMP     RC1
RC3     LAB
        STA_    MTMP
        RET
.*** input helpers (2026) ***
SETXM   LDA_    HUMAN
        ORA
        LA      70H
        JTZ     SX1
        LA      07H
SX1     LL      LO(XMASK)
        LMA
        RET
. UPCASE: the input line (INBUF, up to its CR) in capitals, so that e2e4 and E2E4 read alike.
UPCASE  CELL    INBUF
UC1     LAM
        CP      015
        RTZ
        CP      'a'
        JTC     UC2
        CP      'z'+1
        JFC     UC2
        SU      20H
        LMA
UC2     INL_
        JMP     UC1
. ISALG: Z if the line starts with two algebraic squares (file letter, rank digit, twice), as in E2E4.
ISALG   CELL    INBUF
        CALL    ISFILE
        RFZ
        INL_
        CALL    ISRANK
        RFZ
        INL_
        CALL    ISFILE
        RFZ
        INL_
        JMP     ISRANK
. ISFILE: Z if the character at H:L is a file letter A-H.
ISFILE  LAM
        CP      'A'
        JTC     NOTZ
        CP      'H'+1
        JFC     NOTZ
        XRA
        RET
. ISRANK: Z if the character at H:L is a rank digit 1-8.
ISRANK  LAM
        CP      '1'
        JTC     NOTZ
        CP      '9'
        JFC     NOTZ
        XRA
        RET
NOTZ    LA      1
        ORA
        RET
ALGMV   CELL    INBUF
        CALL    ALGSQ
        LDA
        CALL    ALGSQ
        LEA
        LH      VPG
        LL      LO(PFROM)
        LMD
        LL      LO(PTO)
        LME
        CELL    INBUF+4         ; (where the 8080's H:L stood after the two squares)
        JMP     HUMV
. ALGSQ: the algebraic square at H:L (capital file letter, rank digit) as a 0x88 square in A and B; H:L
. moves past it.
ALGSQ   LAM
        SU      'A'
ALGS2   LBA
        INL_
        LAM
        SU      '1'
        SLC
        SLC
        SLC
        SLC
        ORB
        LBA
        INL_
        LAB
        RET
. ALGSQL: the same for a lower-case file letter (the en passant field of a FEN).
ALGSQL  LAM
        SU      'a'
        JMP     ALGS2
. MCPARS: check the shape of a MicroChess move (two digits 0-7, a minus, two digits 0-7) before the 1979
. code reads it; any other line is an input error (H012C).
MCPARS  CELL    INBUF
        CALL    ISDIG
        INL_
        CALL    ISDIG
        INL_
        LAM
        CP      '-'
        JFZ     H012C
        INL_
        CALL    ISDIG
        INL_
. ISDIG: the character at H:L must be a digit 0-7 (a MicroChess row or column); else the input error H012C.
ISDIG   LAM
        CP      '0'
        JTC     H012C
        CP      '8'
        JFC     H012C
        RET
. SKIPSP: H:L past any spaces (the separators of a FEN's fields).
SKIPSP  LAM
        CP      ' '
        RFZ
        INL_
        JMP     SKIPSP
RAWKEY  PUSH                    ; (H:L kept, as by the monitor)
        CALL    KEYIN
        POP
        ND      07FH
        LBA
        RET
.*** HUMV: the player's move PFROM-PTO, HL: rest ***
. (1979: H086D moved any piece; 2026: only legal moves are accepted, promotion =Q/R/B/N,
. default Q). [2200] the rest of the line is on the input page: its pointer is L.
HUMV    LCL                     ; C: the pointer
        XRA
        STA_    PPRO
        LH      HI(INBUF)
        LLC
        LAM
        CP      '='
        JFZ     HV1
        INL_
        LAM
HV1     CALL    PROLET
        JFZ     HV2
        LCL
        STA_    PPRO
        LH      HI(INBUF)
        LLC
        INL_
        LAM
HV2     STA_    PSUF
        CALL    GENLEG
        LD      HI(MVSTK)       ; D:E: the entry (the 8080's H:L)
        LE      LO(MVSTK)
HV3     LH      VPG
        LL      LO(MVHI)
        LAM
        CPE
        JFZ     HV4
        LL      LO(MVHI)+1
        LAM
        CPD
        JTZ     HVBAD
HV4     LH      VPG
        LL      LO(PFROM)
        LBM
        LL      LO(PTO)
        LCM
        LHD
        LLE
        LAM
        CPB
        JFZ     HV5
        INL_
        LAM
        CPC
        JFZ     HV5
        INL_
        LAM
        ND      7
        JTZ     HVOK
        LBA
        LDA_    PPRO
        ORA
        JFZ     HV6
        LA      7
HV6     CPB
        JTZ     HVOK
HV5     LAE                     ; INX H x4
        AD      4
        LEA
        LAD
        AC      0
        LDA
        JMP     HV3
HVOK    LHD
        LLE
        CALL    GAMEMV
        LDA_    AUTO
        ORA
        CFZ     H0242
        CALL    ENDCHK
        JFZ     H013E
        LDA_    PSUF
        CP      'M'
        JTZ     H0075
        JMP     H00D7
HVBAD   CELL    TXILL
        CALL    H01DA
        JMP     H0075
. PROLET: the piece code of promotion letter A (Q 7, R 6, B 5, N 2); NZ for any other letter.
PROLET  CP      'Q'
        LB      7
        JTZ     PL1
        CP      'R'
        LB      6
        JTZ     PL1
        CP      'B'
        LB      5
        JTZ     PL1
        CP      'N'
        LB      2
        RFZ
PL1     LAB
        RET
.*** GAMEMV: play move (HL) in the game ***
GAMEMV  CALL    SPUSH
        LDA_    NPLY            ; (its high byte stays 0: at most MAXNP plies)
        CP      MAXNP
        JFC     GMFULL
        LLA                     ; H:L = 3 * NPLY + GAME
        LEA
        LH      0
        LD      0
        LAL
        ADL
        LLA
        LAH
        ACH
        LHA
        DADD_
        LD      HI(GAME)
        LE      LO(GAME)
        DADD_
        XCHG_
        CALL    SPOP
        CALL    SPUSH
        LC      3
        CALL    COPYC
        CALL    SPOP
        CALL    MAKE
        LH      VPG
        LL      LO(UNDOP)
        LMI     LO(UNDO)
        LL      LO(UNDOP)+1
        LMI     HI(UNDO)
        LL      LO(NPLY)
        LAM
        AD      1
        LMA
        JMP     KEYREC
GMFULL  CALL    SPOP
        CELL    TXFULL
        CALL    H01DA
        JMP     H013E
.*** TBACK: B command, take back a move (2026) ***
. replays the game from its start without the last two half moves
TBACK   LDA_    NPLY
        ORA
        JTZ     H012C
        SU      1
        JTZ     TB1
        SU      1
TB1     STA_    TMPW
        LL      LO(TMPW)+1
        LMI     0
        CALL    SNAPLD
        LH      VPG
        LL      LO(NPLY)
        LMI     0
        LL      LO(NPLY)+1
        LMA
        LL      LO(UNDOP)
        LMI     LO(UNDO)
        LL      LO(UNDOP)+1
        LMI     HI(UNDO)
        CALL    KEYREC
        LH      VPG
        LL      LO(INP)
        LMI     LO(GAME)
        LL      LO(INP)+1
        LMI     HI(GAME)
TB2     LDA_    TMPW
        ORA
        JTZ     H0072
        SU      1
        LMA
        LHLDV   INP
        CALL    SPUSH
        CALL    GAMEMV
        CALL    SPOP
        LAL
        AD      3
        LLA
        LAH
        AC      0
        LHA
        SHLD_   INP,B
        JMP     TB2
.*** ENDCHK: is the game over? NZ + message if so ***
ENDCHK  CALL    GENLEG
        LH      VPG
        LL      LO(MVHI)
        LAM
        CP      LO(MVSTK)
        JFZ     EC2
        LL      LO(MVHI)+1
        LAM
        CP      HI(MVSTK)
        JFZ     EC2
        CALL    CHKME
        CELL    TXSTAL
        JTZ     ECMSG
        LDA_    STM
        LL      LO(HUMAN)
        CPM
        CELL    H0C96           ;CHECKMATE - I WIN
        JTZ     ECMSG
        CELL    H0C30           ;CHECKMATE - YOU WIN
        JMP     ECMSG
EC2     LDA_    HMC
        CP      100
        CELL    TXD50
        JFC     ECMSG
        CALL    INSUF
        CELL    TXDMAT
        JTZ     ECMSG
        CALL    REPCNT
        CP      2
        CELL    TXDREP
        JFC     ECMSG
        XRA
        RET
ECMSG   CALL    H01DA
        LA      1
        ORA
        RET
. INSUF: Z if neither side can mate (K, K+N, K+B)
INSUF   LC      0
        LB      0
        LH      PLISTH
        LL      LO(PLIST)
IS1     LAM
        CP      0CCH
        JTZ     IS2
        LDL                     ; (PUSH H / POP H: L in D, H known)
        LLA
        LH      BRDH
        LAM
        ND      7
        LLD
        LH      PLISTH
        CP      3
        JTZ     IS2
        LBA
        LAC
        AD      1
        LCA
IS2     INL_
        CP      LO(PLIST)+32
        JFZ     IS1
        LAC
        ORA
        RTZ
        SU      1
        RFZ
        LAB
        CP      2
        RTZ
        CP      5
        RET
.*** GENLEG: the legal moves, MVSTK..MVHI ***
GENLEG  LH      VPG
        LL      LO(MVPUT)
        LMI     LO(MVSTK)
        LL      LO(MVPUT)+1
        LMI     HI(MVSTK)
        CALL    CHKME
        STA_    INCHK
        XRA
        LL      LO(CAPONL)
        LMA
        CALL    NOKILL
        CALL    GEN
        LH      VPG
        LL      LO(MVCUR)
        LMI     LO(MVSTK)
        LL      LO(TMPW)
        LMA
        LL      LO(MVCUR)+1
        LMI     HI(MVSTK)
        LL      LO(TMPW)+1
        LMA
        LL      LO(MVPUT)
        LAM
        LL      LO(MVHI)
        LMA
        LL      LO(MVPUT)+1
        LAM
        LL      LO(MVHI)+1
        LMA
GL1     CALL    ATEND
        JTZ     GL3
        CALL    MAKE
        CALL    ILLEG
        CALL    SPSHA
        CALL    UNMAKE
        CALL    SPOPA
        ORA                     ; (POP PSW: ILLEG's Z/NZ goes with its A)
        JFZ     GL2
        LDE_    TMPW
        LHLDV   MVCUR
        LC      4
        CALL    COPYC
        SDE_    TMPW
GL2     CALL    NEXTMV
        JMP     GL1
GL3     LH      VPG
        LL      LO(TMPW)
        LAM
        LL      LO(MVHI)
        LMA
        LL      LO(MVPUT)
        LMA
        LL      LO(TMPW)+1
        LAM
        LL      LO(MVHI)+1
        LMA
        LL      LO(MVPUT)+1
        LMA
        RET
. NOKILL: no killer moves (0FFH matches no move): perft and the list of legal moves run the generator
. without the search's move ordering.
NOKILL  LH      VPG
        LA      0FFH
        LL      LO(KIL1)
        LMA
        LL      LO(KIL1)+1
        LMA
        LL      LO(KIL2)
        LMA
        LL      LO(KIL2)+1
        LMA
        RET
NEXTMV  LH      VPG             ; MVCUR + 4
        LL      LO(MVCUR)
        LAM
        AD      4
        LMA
        LL      LO(MVCUR)+1
        LAM
        AC      0
        LMA
        RET
. ATEND: Z if MVCUR = MVHI (HL = MVCUR, DE = MVHI)
ATEND   LDE_    MVHI
        LL      LO(MVCUR)
        LAM
        LL      LO(MVCUR)+1
        LHM
        LLA
        CPE
        RFZ
        LAH
        CPD
        RET
