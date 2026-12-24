; program.asm: CalcSim Chess CoCo: board, clocks, list of moves, keyboard.
;
; It lies in the block at $E000, which both maps of the memory have in common. Task 0 is the search's map; task 1 shows the screen's
; four blocks at $2000 to $9FFF. Block $0000 (stack, board, tables by slot, list of moves) is the same in both; the plies' pages
; are not, so whatever needs a node's page runs in task 0. DP stays on ply 0's page. The screen is 320 x 192 in 16 colours (SM 1.5).
SCREEN  EQU $2000       ; in task 1
LINE    EQU 160         ; bytes a line, two pixels a byte
TASK    EQU $FF91
FIELDS  EQU 60          ; ticks a second

        ORG $E000
PROG    EQU *
ENTRY   ORCC #$50
        STY HASDISK             ; $D15C from the disk's loader
        CLRA
        TFR A,DP
        LDS #STACK
        JSR VIDEO
        IF H6309
        PSHS D                  ; an HD6309? (The 6309 Book, 4.2) COMD turns A and B round, the 68B09E does COMA
        FDB $1043
        CMPB 1,S
        PULS D
        BNE EN1
        LDX #TNOCHIP
        LDU #SCREEN+80*LINE+31
        JSR PRINT
EN0     BRA EN0
EN1     EQU *
        ENDIF
        LDA #FRAMES>>8
        TFR A,DP
        JSR INIT                ; (native mode from here on)
        JSR RECS
        LDA #$7E                ; JMP, for the machine's interrupt entries in the page $FE00 and the HD6309's trap at 0
        STA >$FEF7
        LDX #TICK
        STX >$FEF8
        LDB #$3B                ; RTI
        STB >$FEF4
        STB >$FEFD
        STB >$FEFA
        STA >$0000
        LDX #TRAP
        STX >$0001
        LDX #0
        STX >TICKS
        LDA #8                  ; the interrupt at the lower border
        STA >$FF92
        LDA #$68                ; map on, IRQ on, page $FE00 constant
        STA >$FF90
        JSR ALIVE               ; a game from before a RESET?
        BEQ RESUME
        LDX #VARS1              ; no: a clean start
EN2     CLR ,X+
        CMPX #VARSEND
        BNE EN2
        LDD #15*FIELDS
        STD LEVEL
        LDA #1
        STA FRANZ               ; Franz has Black
        STA SOUNDON
        JSR SENSE
        STA TV
        ANDCC #$EF
        BRA NEWGAME
RESUME  LDA TV
        JSR COLOURS
        ANDCC #$EF
        LDD PLYNO1
        JMP REPLAY

; ALIVE: Z set: the variables hold a game that a RESET has interrupted: the mark is there, the sum over the moves is right, and on an
; HD6309 the register V still has what this program put there; V loses it only with the power.
ALIVE   EQU *
        IF H6309
        TFR V,D
        CMPD #MARK
        BNE AL9
        ENDIF
        LDX #BACKUP
        LDY #VARS1
        LDU #VARSEND
        BSR COPY
        LDD MARKED
        CMPD #MARK
        BNE AL9
        LDD PLYNO1
        CMPD #MAXGAME
        BHI AL8
        BSR SUMUP
        CMPD GAMESUM
        BNE AL9
        ORCC #4
AL9     RTS
AL8     ANDCC #$FB
        RTS
MARK    EQU $F309
; The machine's start-up writes over the program's own block when RESET is pressed. The upper part of the pictures' block it leaves
; alone (measured: screen/, survey=yes), so the variables have a copy there, made before every move.
BACKUP  EQU $B800               ; in task 1

; COPY: from X to Y, up to Y = U, in task 1's map. Clobbers D, X, Y (and W).
COPY    LDA #1
        STA >TASK
        IF H6309
        TFR U,W
        SUBR Y,W
        TFM X+,Y+
        ELSE
        PSHS U
CO1     LDD ,X++
        STD ,Y++
        CMPY ,S
        BLO CO1
        PULS U
        ENDIF
        CLR >TASK
        RTS
; SUMUP: D = the sum over the moves played, the level and the sides.
SUMUP   LDY PLYNO1
        LDX #GAME
        LDD LEVEL
        ADDD FRANZ              ; and FLIP
SU1     LEAY 0,Y
        BEQ SU2
        ADDD ,X++
        LEAY -1,Y
        BRA SU1
SU2     RTS

; ==== a game =========================================================================================================
NEWGAME LDS #STACK
        JSR FRESH
        LDX #0
        STX PLYNO1
        STX CLOCKS
        STX CLOCKS+2
        STX CLOCKS+4
        STX CLOCKS+6
        JSR LAYOUT
TURN    LDS #STACK
        JSR SUMUP               ; what a RESET will be checked against
        STD GAMESUM
        LDD #MARK
        STD MARKED
        IF H6309
        TFR D,V
        ENDIF
        LDX #VARS1
        LDY #BACKUP
        LDU #BACKUP+VARSEND-VARS1
        JSR COPY
        JSR DRAWBD
        JSR TUNE                ; what the last move sounds like
        LDD >TICKS
        STD SINCE
        LDA <BLACKTM
        BEQ TU1
        LDA #1
TU1     STA MOVER
        JSR DRAWCL
        JSR ENDTEST
        BEQ TU2
        TST HOLD                ; the game is over: X = why
        BNE TU5
        JSR SAY
TU5     CLR HOLD
        LDA #1
        STA OVER
        JMP ASK
TU2     CLR OVER
        LDA MOVER
        CMPA FRANZ
        BNE TU3
        JSR SEARCHM
        BRA TURN
TU3     LDX #TYOURS
        TST HOLD
        BNE TU4
        JSR SAY
TU4     CLR HOLD
ASK     JSR READLN
        LDX #WORDS              ; a command?
AS1     LDU ,X++                ; its routine; 0 ends the table
        BEQ AS3
        LDY #TYPED
AS2     LDA ,X+
        BEQ AS2B
        CMPA ,Y+
        BEQ AS2
AS2A    LDA ,X+                 ; not this one
        BNE AS2A
        BRA AS1
AS2B    PSHS U
        JSR CHARGE
        RTS                     ; to the routine
AS3     TST OVER
        BNE ASK
        JSR FINDMV              ; a move?
        BEQ AS4
        PSHS D
        CLR TYPED               ; the line is done with
        JSR PROMPT
        PULS D
        JSR DOMOVE
        JMP TURN
AS4     LDX #TNOMOVE
        JSR SAY
        BRA ASK
WORDS   FDB NEWGAME
        FCC "new"
        FCB 0
        FDB CGO
        FCC "go"
        FCB 0
        FDB CHAND
        FCC "hand"
        FCB 0
        FDB CHELP
        FCC "help"
        FCB 0
        FDB CSAVE
        FCC "save"
        FCB 0
        FDB CLOAD
        FCC "load"
        FCB 0
        FDB CTV
        FCC "tv"
        FCB 0
        FDB CSOUND
        FCC "sound"
        FCB 0
        FDB CFLIP
        FCC "flip"
        FCB 0
        FDB CBACK
        FCC "back"
        FCB 0
        FDB CTIME
        FCC "time"
        FCB 0
        FDB 0

CGO     CLR TYPED
        JSR PROMPT
        LDA MOVER               ; Franz takes the side to move
CGO1    STA FRANZ
        JSR NAMES
        JMP TURN
; CHAND: both sides are moved by hand.
CHAND   LDA #2
        BRA CGO1
; ---- games on the disk ---------------------------------------------------------------------------------------------------
; A game: RECID, then LEVEL, FRANZ, FLIP; CLOCKS; the sum; the number of half-moves; the moves.
RECORD  EQU $3000
RECID   FCC "FRANZ1"
RECDATA EQU RECORD+6
CSAVE   LDX #TSAVES
        JSR DISKIN
        LDX #RECID
        LDY #RECORD
PSV1     LDA ,X+
        STA ,Y+
        CMPY #RECDATA
        BNE PSV1
        LDD LEVEL
        STD ,Y++
        LDD FRANZ
        STD ,Y++
        LDX #CLOCKS
PSV2     LDD ,X++
        STD ,Y++
        CMPX #CLOCKS+8
        BNE PSV2
        LDD GAMESUM
        STD ,Y++
        LDD PLYNO1
        STD ,Y++
        LDX #GAME
PSV3     LDD ,X++
        STD ,Y++
        CMPX #GAME+2*MAXGAME
        BNE PSV3
        LDA #1
        JSR DISKDO
        JSR DISKOUT
        LDX #TSAVED
        TSTA
        BEQ SV4
        BSR DISKSAY
SV4     LDA #1                  ; the text stays until a key goes down
        STA HOLD
        JSR SAY
        JMP TURN
; DISKSAY: X = the text for the error A.
DISKSAY LDX #DTEXTS-2
        LSLA
        LDX A,X
        RTS
DTEXTS  FDB TNOGAME,TNOREAD,TFULL,TPROT

CLOAD   LDX #TLOADS
        JSR DISKIN
        LDA #2
        JSR DISKDO
        TSTA
        BNE LD9
        LDX #RECID              ; one of this program's games, whole?
        LDY #RECORD
LD1     LDA ,X+
        CMPA ,Y+
        BNE LD8
        CMPY #RECDATA
        BNE LD1
        LDD RECDATA+14
        CMPD #MAXGAME
        BHI LD8
        TFR D,Y
        LDX #RECDATA+16
        LDD RECDATA
        ADDD RECDATA+2
        JSR SU1
        CMPD RECDATA+12
        BNE LD8
        LDX #RECDATA
        LDD ,X++
        STD LEVEL
        LDD ,X++
        STD FRANZ
        LDY #CLOCKS
LD2     LDD ,X++
        STD ,Y++
        CMPY #CLOCKS+8
        BNE LD2
        LEAX 2,X
        LDD ,X++
        STD PLYNO1
        LDY #GAME
LD3     LDD ,X++
        STD ,Y++
        CMPY #GAME+2*MAXGAME
        BNE LD3
        BSR DISKOUT
        CLR OVER
        LDD >TICKS
        STD SINCE
        LDD PLYNO1
        JMP REPLAY
LD8     LDA #2
LD9     BSR DISKOUT
        JSR DISKSAY
        JMP SV4

; DISKIN: is there a disk and a figure from 1 to 9 behind the command? Then the line says X, the disk's block is at $2000 and no interrupt comes.
DISKIN  LDD HASDISK
        CMPD #$D15C
        BNE DI30
        LDB TYPED+5
        CMPB #'1
        BLO DI31
        CMPB #'9
        BHI DI31
        STB WKIND
        JSR SAY
        ORCC #$50
        LDA #$36
        STA >$FFA1
        RTS
DI30    LDX #TNODISK
        BRA DI32
DI31    LDX #TFIGURE
DI32    LEAS 2,S
        JMP SV4
; DISKDO: the operation A. A = its result.
DISKDO  LDB WKIND
        IF H6309
        LDMD #0                 ; the disk ROM expects the 68B09E's interrupts
        ENDIF
        JSR $2000
        IF H6309
        LDMD #1
        ENDIF
        RTS
; DISKOUT: the engine's block again. Keeps A.
DISKOUT LDB #$39
        STB >$FFA1
        ANDCC #$EF
        RTS

CTV     LDA TV                  ; the other palette
        EORA #1
        STA TV
        JSR COLOURS
        JMP TURN
CSOUND  LDA SOUNDON             ; on or off; on says so
        EORA #1
        STA SOUNDON
        LDA #1
        STA TOPLAY
        JMP TURN
CFLIP   LDA FLIP
        EORA #1
        STA FLIP
        JSR LAYOUT
        JMP TURN
CTIME   LDY #TYPED+4            ; seconds a move, 1 to 999
        LDD #0
        STD NUM
CT1     LDA ,Y+
        BEQ CT2
        SUBA #'0
        BLO CT1
        CMPA #9
        BHI CT1
        PSHS A
        LDA NUM+1
        LDB #10
        MUL
        ADDB ,S+
        ADCA #0
        STD NUM
        BRA CT1
CT2     LDA NUM
        LDB #FIELDS
        MUL
        PSHS B
        LDA NUM+1
        LDB #FIELDS
        MUL
        ADDA ,S+
        CMPD #0
        BEQ CT3
        STD LEVEL
        JSR SHOWLEV
CT3     JMP TURN

; CBACK: the last two half-moves are taken back: the game is played again without them.
CBACK   LDD PLYNO1
        SUBD #2
        BPL CB1
        LDD #0
CB1     EQU *
REPLAY  STD UNTIL               ; the first D half-moves again from the start
        JSR FRESH
        LDD #0
        STD PLYNO1
        JSR LAYOUT
        LDX #TREPLAY
        JSR SAY
CB2     LDD PLYNO1
        CMPD UNTIL
        BEQ CB3
        LSLB
        ROLA
        LDX #GAME
        LDD D,X
        JSR PLAYMV
        BRA CB2
CB3     JSR SHOWLST
        JMP TURN

; CHELP: the help page, until a key goes down.
CHELP   LDA #1                  ; no clock on this page
        STA HIDDEN
        JSR WIPE
        LDX #HELP
        LDU #SCREEN+2*LINE+10
        LDA #HELPN              ; lines
HE1     PSHS A
        PSHS U
        JSR PRINT
        PULS U
        LEAU 9*LINE,U
        PULS A
        DECA
        BNE HE1
HE2     JSR GETKEY
        CLR HIDDEN
        JSR CHARGE
        JSR LAYOUT
        LDX #TYPED              ; the line begins again
        STX CURSOR
        CLR ,X
        JMP TURN

; SHOWLEV: the last line: seconds a move, and where help is.
SHOWLEV LDD LEVEL
        STD NUM+2
        LDD #0
        STD NUM
        LDD #FIELDS
        JSR DIVIDE
        LDU #TLEVEL
        JSR DEC3
        LDX #TLEVEL
        LDU #SCREEN+184*LINE+100
        JMP PRINT

; FRESH: the start position, an empty table and history.
FRESH   LDX #START
        LDY #SETB
FR1     LDA ,X+
        STA ,Y+
        CMPX #START+68
        BNE FR1
        JSR SETUP
        JSR RESET
        LDA #$FF
        STA LASTF
        STA LASTT
        CLR ROWS
        RTS

; ==== the moves ======================================================================================================
; SEARCHM: Franz thinks and moves.
SEARCHM LDX #TTHINKS
        JSR SAY
        LDA #30
        STA >MAXDEP
        LDD LEVEL
        STD >TLIMIT
        CLR STOPKEY
        JSR THINK
        LDD >TICKS
        SUBD SINCE
        STD SPENT
        JSR INFO
        LDD >BESTMOV
; DOMOVE: the move D: the mover's clock, the list, the game.
DOMOVE  PSHS D
        BSR CHARGE
        PULS D
        JSR PLAYMV
        LDX #TEXT               ; its sound: 1 a move, 2 a capture, 3 a check, 4 mate
        LDB #1
DO2     LDA ,X+
        BEQ DO5
        CMPA #'x
        BNE DO3
        LDB #2
DO3     CMPA #43
        BNE DO4
        LDB #3
DO4     CMPA #35
        BNE DO2
        LDB #4
DO5     STB TOPLAY
        JMP SHOWLST
; CHARGE: the time since SINCE goes on the clock of the side to move, unless the game is over.
CHARGE  TST OVER
        BNE DO1
        LDX #CLOCKS
        LDB MOVER
        LSLB
        LSLB
        ABX
        LDD >TICKS
        SUBD SINCE
        ADDD 2,X
        STD 2,X
        BCC DO1
        LDD ,X
        ADDD #1
        STD ,X
DO1     LDD >TICKS
        STD SINCE
        RTS
; PLAYMV: the move D is played and written down.
PLAYMV  STD MOVEW
        LDX #GAME
        LDY PLYNO1
        CMPY #MAXGAME
        BHS PM1
        PSHS D
        TFR Y,D
        LSLB
        ROLA
        LEAX D,X
        PULS D
        STD ,X
PM1     JSR WRITE               ; the move's text, from the position before it
        LDD MOVEW
        ANDA #$77
        ANDB #$77
        STA LASTF
        STB LASTT
        LDD MOVEW
        JSR GAMEMOV
        JSR INCHKR
        BEQ PM3
        JSR ROOTGEN             ; no move left: mate
        LDA #43
        TST >RCOUNT
        BNE PM2
        LDA #35
PM2     LDX TEXTEND
        STA ,X
PM3     JSR LISTIT
        LDX PLYNO1
        LEAX 1,X
        STX PLYNO1
        RTS

; KINDOF: B = the kind k of the move D: 0 for a plain one or e.p., 4 castling, else the piece promoted to.
KINDOF  TSTA
        BMI KI1
        CLRB
        RTS
KI1     PSHS B
        CLRB
        BITA #8
        BEQ KI2
        ORB #4
KI2     PULS A
        BITA #$80
        BEQ KI3
        ORB #2
KI3     BITA #8
        BEQ KI4
        ORB #1
KI4     RTS

; FINDMV: the line typed as a move of the root's list (e2e4, e7e8q). Z clear: D = the move.
FINDMV  LDY #TYPED
        BSR FISQ
        BMI FINONE
        STB WFROM
        BSR FISQ
        BMI FINONE
        STB WTO
        LDB #7                  ; a promotion: the queen unless another piece is named
        LDX #PROMOS
PFI1     LDA ,X+
        BEQ FI2
        CMPA ,Y
        BNE FI1A
        LDB ,X
FI1A    LEAX 1,X
        BRA PFI1
FI2     STB WKIND
        JSR ROOTGEN
        LDX #MVW
        LDA >RCOUNT
FI3     BEQ FINONE
        STA COUNT
        LDD ,X++
        STD MOVEW
        ANDA #$77
        ANDB #$77
        CMPD WFROM
        BNE FI4
        LDD MOVEW
        BSR KINDOF
        BITB #3
        BEQ FI5
        CMPB WKIND
        BEQ FI5
FI4     LDA COUNT
        DECA
        BRA FI3
FI5     LDD MOVEW
        ANDCC #$FB
        RTS
FINONE  ORCC #4
        RTS
; B = the square of the two characters at Y, bit 7 set: none
FISQ    LDA ,Y+
        SUBA #'a
        CMPA #7
        BHI PFI9
        STA WKIND
        LDB ,Y+
        SUBB #'1
        CMPB #7
        BHI PFI9
        LSLB
        LSLB
        LSLB
        LSLB
        ADDB WKIND
        RTS
PFI9     LDB #$80
        RTS
PROMOS  FCB 'n,2,'b,5,'r,6,'q,7,0

; ENDTEST: is the game over? Z clear: X = the text.
ENDTEST JSR ROOTGEN
        TST >RCOUNT
        BNE ET3
        JSR INCHKR
        BNE ET2
        LDX #TSTALE
        LDB #1
        JMP ETYES
ET2     LDX #TWHITE
        LDB #2
        LDA <BLACKTM
        LBNE ETYES
        LDX #TBLACK
        LDB #3
        JMP ETYES
ET3     LDA <HMC
        CMPA #100
        BLO ET4
        LDX #TFIFTY
        LDB #4
        BRA ETYES
ET4     CLR COUNT               ; the third time this position?
        LDB >GAMELEN
        STB WKIND
        LDA <HMC
        STA WTO
ET5     LDA WTO
        SUBA #2
        BLO ET7
        STA WTO
        LDB WKIND
        SUBB #2
        STB WKIND
        LDA #4
        MUL
        ADDD #GKEYS
        TFR D,X
        LDD ,X
        CMPD <KEY
        BNE ET5
        LDD 2,X
        CMPD <KEY+2
        BNE ET5
        INC COUNT
        BRA ET5
ET7     LDA COUNT
        CMPA #2
        BLO ET8
        LDX #TTHIRD
        LDB #5
        BRA ETYES
ET8     CLR COUNT               ; bare kings, or one minor piece
        LDB #$10
ET9     LDX #PL
        LDA B,X
        BMI ET10
        LDX #CODES
        LDA B,X
        ANDA #7
        CMPA #3
        BEQ ET10
        CMPA #1
        BEQ ETNO
        CMPA #6
        BHS ETNO
        INC COUNT
ET10    INCB
        CMPB #$30
        BNE ET9
        LDA COUNT
        CMPA #2
        BHS ETNO
        LDX #TDEAD
        LDB #6
ETYES   STB SAID
        LDA #1
        RTS
ETNO    CLR SAID
        CLRA
        RTS

; ==== texts ==========================================================================================================
; WRITE: TEXT = the move MOVEW before it is made: Ng1-f3, e7xd8Q, O-O. TEXTEND: behind it.
WRITE   LDX #TEXT
        LDA #32
WR1     STA ,X+
        CMPX #TEXT+8
        BNE WR1
        CLR ,X
        LDU #TEXT
        LDD MOVEW
        JSR KINDOF
        STB WKIND
        CMPB #4
        BNE WR2
        LDX #TSHORT
        LDA MOVEW+1
        BITA #4                 ; to the g-file
        BNE WR1A
        LDX #TLONG
WR1A    LDA ,X+
        BEQ WR9
        STA ,U+
        BRA WR1A
WR2     LDX #BRD
        LDA MOVEW
        ANDA #$77
        LDB A,X
        LDX #CODES
        LDB B,X
        ANDB #7
        STB COUNT
        CMPB #1
        BEQ WR3
        LDX #LETTERS
        LDA B,X
        STA ,U+
WR3     LDA MOVEW
        BSR WRSQ
        LDA MOVEW+1
        ANDA #$77
        LDX #BRD
        LDB A,X
        BNE WR4
        LDA COUNT               ; e.p.: a pawn that changes its file
        CMPA #1
        BNE WR3A
        LDA MOVEW
        EORA MOVEW+1
        BITA #7
        BNE WR4
WR3A    LDA #45
        BRA WR5
WR4     LDA #'x
WR5     STA ,U+
        LDA MOVEW+1
        BSR WRSQ
        LDB WKIND
        BEQ WR9
        LDX #LETTERS
        LDA B,X
        STA ,U+
WR9     STU TEXTEND
        RTS
WRSQ    PSHS A
        ANDA #7
        ADDA #'a
        STA ,U+
        PULS A
        LSRA
        LSRA
        LSRA
        LSRA
        ANDA #7
        ADDA #'1
        STA ,U+
        RTS
LETTERS FCC " PNK?BRQ"

; LISTIT: TEXT into the list of moves, which holds the last LISTROWS pairs.
LISTIT  LDB PLYNO1+1
        BITB #1
        BNE LI5
        LDA ROWS                ; White's move begins a line
        CMPA #LISTROWS
        BLO LI2
        LDX #LIST               ; full: all lines one up
        IF H6309
        TFR X,Y
        LEAX 21,X
        LDW #21*(LISTROWS-1)
        TFM X+,Y+
        ELSE
LI1     LDA 21,X
        STA ,X+
        CMPX #LIST+21*(LISTROWS-1)
        BNE LI1
        ENDIF
        LDA #LISTROWS-1
LI2     INCA
        STA ROWS
        BSR LIROW
        LDB #20
        LDA #32
LI3     STA ,X+
        DECB
        BNE LI3
        CLR ,X
        LDD PLYNO1
        LSRA
        RORB
        ADDD #1
        BSR LIROW
        LEAU ,X
        JSR DEC3
        LDB #4
        BRA LI6
LI5     LDB #12
LI6     BSR LIROW
        ABX
        LDY #TEXT
        LDB #8
LI7     LDA ,Y+
        STA ,X+
        DECB
        BNE LI7
        RTS
; SHOWLST: the list on the screen.
SHOWLST CLR COUNT
SL1     LDA COUNT
        CMPA ROWS
        BHS SL9
        INCA
        BSR LIROW1
        PSHS X
        LDA COUNT
        LDB #5                  ; eight lines of 160 bytes a row: 5 * 256
        MUL
        TFR B,A
        CLRB
        ADDD #SCREEN+6*8*LINE+100
        TFR D,U
        PULS X
        JSR PRINT
        INC COUNT
        BRA SL1
SL9     RTS
; X = the list's line A, from 1 (LIROW: the last)
LIROW   LDA ROWS
LIROW1  PSHS B
        DECA
        LDB #21
        MUL
        LDX #LIST
        LEAX D,X
        PULS B,PC

; DEC3: the number D, three places, blanks in front, to U.
DEC3    STD NUM+2
        LDD #0
        STD NUM
        LEAU 3,U
        LDB #3
DE1     PSHS B
        LDD #10
        JSR DIVIDE
        STD NUM+2
        LDD #0
        STD NUM
        LDA REM+1
        ADDA #'0
        STA ,-U
        PULS B
        DECB
        BNE DE1
        LDB #2
DE2     LDA ,U
        CMPA #'0
        BNE DE3
        LDA #32
        STA ,U+
        DECB
        BNE DE2
DE3     RTS

; DIVIDE: D = NUM / D, REM the rest; the quotient must fit 15 bits.
DIVIDE  STD DIVISOR
        IF H6309
        LDQ NUM
        DIVQ DIVISOR
        STD REM
        TFR W,D
        RTS
        ELSE
        LDX #16
        LDD NUM
DI20    LSL NUM+3
        ROL NUM+2
        ROLB
        ROLA
        BCS DI21
        CMPD DIVISOR
        BLO DI22
DI21    SUBD DIVISOR
        INC NUM+3
DI22    LEAX -1,X
        BNE DI20
        STD REM
        LDD NUM+2
        RTS
        ENDIF

; INFO: depth, score and speed of the search just made.
INFO    LDA >BESTDEP
        LBEQ IN9                 ; one legal move: nothing was searched
        TFR A,B
        CLRA
        LDU #TDEPTH+5
        JSR DEC3
        LDX #TPLUS
        LDD >BESTSC
        BPL IN1
        LDX #TMINUS
        NEGATE
IN1     LDA ,X
        STA TSCORE+6
        LDD >BESTSC
        BPL IN2
        NEGATE
IN2     CMPD #MATEB
        BLO IN3
        LDX #TMATE
        BRA IN4
IN3     STD NUM+2
        LDD #0
        STD NUM
        LDD #100
        JSR DIVIDE
        LDX REM
        PSHS X
        LDU #TSCORE+7
        JSR DEC3
        PULS D
        STD NUM+2
        LDD #0
        STD NUM
        LDD #10
        JSR DIVIDE
        ADDB #'0
        STB TSCORE+11
        LDB REM+1
        ADDB #'0
        STB TSCORE+12
        LDX #TSCORE
IN4     PSHS X
        LDX #TDEPTH
        LDU #SCREEN+18*8*LINE+100
        JSR PRINT
        PULS X
        LDU #SCREEN+19*8*LINE+100
        JSR PRINT
        LDD >NODES+2            ; nodes a second = nodes * 60 / ticks
        IF H6309
        MULD #FIELDS
        STQ NUM
        ELSE
        LDA >NODES+3
        LDB #FIELDS
        MUL
        STD NUM+2
        LDA >NODES+2
        LDB #FIELDS
        MUL
        STA NUM+1
        CLR NUM
        ADDB NUM+2
        STB NUM+2
        BCC IN5
        INC NUM+1
IN5     EQU *
        ENDIF
        LDD SPENT
        BEQ IN9
        JSR DIVIDE
        LDU #TNODES
        JSR DEC3
        LDX #TNODES
        LDU #SCREEN+20*8*LINE+100
        JMP PRINT
IN9     RTS

; ==== the keyboard ===================================================================================================
; READLN: a line at TYPED, lower case, 0 at its end. ENTER ends it, the left arrow deletes.
READLN  LDX #TYPED
        STX CURSOR
RD1     CLR ,X
        JSR PROMPT
RD2     JSR GETKEY
        LDX CURSOR
        CMPA #1                 ; F1
        BNE RD2A
        LEAS 2,S
        JMP CHELP
RD2A    CMPA #13
        BEQ RD9
        CMPA #8
        BNE RD3
        CMPX #TYPED
        BEQ RD2
        LEAX -1,X
        STX CURSOR
        BRA RD1
RD3     CMPX #TYPED+8
        BEQ RD2
        STA ,X+
        STX CURSOR
        BRA RD1
RD9     CMPX #TYPED
        BEQ RD2
        CLR ,X
        RTS
PROMPT  LDX #TPROMPT
        LDU #SCREEN+22*8*LINE+100
        JSR PRINT
        LDX #TYPED
        LDU #SCREEN+22*8*LINE+100+6
        JSR PRINT
        LDX #TCURSOR
        JMP PRINT

; GETKEY: A = the next key. The interrupt has put it aside, so nothing typed while the program draws is lost.
GETKEY  JSR CLOCKUP
        LDB KEYOUT
        CMPB KEYIN
        BEQ GETKEY
        LDX #KEYBUF
        LDA B,X
        INCB
        ANDB #7
        STB KEYOUT
        RTS
; SCAN: A = the key that is down, 0: none. (SM 5.6: a column is asked by a 0 at port B, a key answers with a 0 at port A.)
SCAN    LDX #KEYS
        LDA #$FE
SC1     STA >$FF02
        LDB >$FF00
        COMB
        ANDB #$7F
        CMPX #KEYS+7            ; the shift keys are no key
        BNE SC2
        ANDB #$3F
SC2     TSTB
        BNE SC4
        LEAX 1,X
        ORCC #1
        ROLA
        BCS SC1
        CLRA
        RTS
SC4     LSRB                    ; the row
        BCS SC5
        LEAX 8,X
        BRA SC4
SC5     LDA ,X
        RTS
KEYS    FCC "@abcdefg"
        FCC "hijklmno"
        FCC "pqrstuvw"
        FCB 'x,'y,'z,0,0,8,0,32
        FCC "01234567"
        FCC "89:;,-./"
        FCB 13,0,3,0,0,1,0,0    ; ENTER, BREAK, F1

; TICK: the interrupt at the lower border, sixty times a second: the counter, and the keyboard. It works in both maps. With no key
; down it asks all columns at once and is done; a contact that bounces is seen once, because the next look is a sixtieth later.
TICK    LDA >$FF92              ; reading the register takes the request back
        LDX >TICKS
        LEAX 1,X
        STX >TICKS
        CLR >$FF02
        LDA >$FF00
        COMA
        ANDA #$7F
        BEQ TI2
        BSR SCAN
        CMPA HELD
        BEQ TI9
        CMPA #3                 ; BREAK is for the search
        BNE TI1
        STA STOPKEY
        BRA TI2
TI1     TSTA
        BEQ TI2
        LDX #KEYBUF
        LDB KEYIN
        STA B,X
        INCB
        ANDB #7
        CMPB KEYOUT             ; full: this one is lost
        BEQ TI2
        STB KEYIN
TI2     STA HELD
TI9     RTI

; WHILE: the search calls this every sixteen nodes: the clock on the screen, BREAK for "move now".
WHILE   LDD >TICKS
        SUBD DRAWN
        CMPD #FIELDS/2
        BLO WH9
        IF H6309
        PSHSW
        ENDIF
        PSHS Y,U,DP
        LDA STOPKEY
        BEQ WH1
        LDD #0
        STD >TLIMIT
WH1     JSR CLOCKUP
        PULS Y,U,DP
        IF H6309
        PULSW
        ENDIF
WH9     RTS

; ==== sound ==========================================================================================================
; TUNE: the sound TOPLAY, 0 none. A sine from a table goes to the DAC 8,000 times a second and dies away. The GIME's interval timer
; gives the time, not the processor, so both processors sound alike. Its request is asked for at $FF93; no interrupt is taken.
SAMPLE  EQU 1790                ; 14.318 MHz / 8,000
TUNE    LDA TOPLAY
        CLR TOPLAY
        TST SOUNDON
        LBEQ SO9
        LDX #SOUNDS
        LDB A,X
        LBEQ SO9
        ABX                     ; its notes
        LDA #$20                ; the timer counts 70 ns (and task 0 stays)
        STA >TASK
        STA >$FF93
        LDD #SAMPLE
        STB >$FF95
        STA >$FF94              ; the upper byte starts it
SO1     LDD ,X++                ; step of the phase, length in 32 samples; 0 ends
        BEQ SO8
        STA STEP
        STB LENGTH
        LDA #$FF
        STA LOUD
        CLR PHASEAT
SO2     LDB #32
SO3     PSHS B
        LDA PHASEAT
        ADDA STEP
        STA PHASEAT
        LSRA
        LSRA
        LSRA
        LDY #SINE
        LDA A,Y                 ; 0 to 255, middle 128
        LDB LOUD
        MUL
        PSHS A
        LDA LOUD                ; the middle stays where it is: + (256 - loudness) / 2
        COMA
        LSRA
        ADDA ,S+
        ANDA #$FC
        ORA #2
SO4     LDB >$FF93
        BITB #$20
        BEQ SO4
        STA >$FF20
        PULS B
        DECB
        BNE SO3
        LDA LOUD                ; an eighth less every 4 ms
        LSRA
        LSRA
        LSRA
        NEGA
        ADDA LOUD
        STA LOUD
        DEC LENGTH
        BNE SO2
        BRA SO1
SO8     LDA #$82
        STA >$FF20
        CLR >$FF93
        CLR >TASK
SO9     RTS
; WAKE: the DAC to the loudspeaker, at rest in its middle. It stays so: switching it for every sound would click.
WAKE    EQU *
        LDA >$FF01              ; both select lines 0: the DAC (SM 5.8)
        ANDA #$F7
        STA >$FF01
        LDA >$FF03
        ANDA #$F7
        STA >$FF03
        LDA #$82                ; the middle; bit 1 is the serial line, at rest
        STA >$FF20
        LDA >$FF23              ; sound on
        ORA #8
        STA >$FF23
        RTS
SOUNDS  FCB 0,SND1-SOUNDS,SND2-SOUNDS,SND3-SOUNDS,SND4-SOUNDS
SND1    FCB 21,10,0,0           ; 656 Hz
SND2    FCB 21,5,14,12,0,0      ; and 438 Hz
SND3    FCB 28,10,28,14,0,0     ; 875 Hz twice
SND4    FCB 28,14,21,14,14,30,0,0
SINE    FCB 140,165,188,209,226,240,250,254,254,250,240,226,209,188,165,140,116,91,68,47,30,16,6,2,2,6,16,30,47,68,91,116

; ==== the clocks =====================================================================================================
; CLOCKUP: the clock of the side to move, twice a second.
CLOCKUP LDA HIDDEN
        ORA OVER
        LBNE WH9
        LDD >TICKS
        SUBD DRAWN
        CMPD #FIELDS/2
        LBLO WH9
; DRAWCL: both clocks.
DRAWCL  LDD >TICKS
        STD DRAWN
        CLRA
        BSR ONECL
        LDA #1
ONECL   STA CLOCKOF
        LDX #CLOCKS
        TFR A,B
        LSLB
        LSLB
        ABX
        LDD #0
        LDB CLOCKOF
        CMPB MOVER
        BNE CL20
        LDD >TICKS
        SUBD SINCE
        BRA CL21
CL20    CLRB
CL21    ADDD 2,X
        STD NUM+2
        LDD ,X
        ADCB #0
        ADCA #0
        STD NUM
        LDD #FIELDS             ; seconds,
        JSR DIVIDE
        STD NUM+2
        LDD #0
        STD NUM
        LDD #3600               ; hours,
        JSR DIVIDE
        ADDB #'0
        STB TCLOCK
        LDD REM
        STD NUM+2
        LDD #0
        STD NUM
        LDD #60                 ; minutes and seconds
        JSR DIVIDE
        LDX #TCLOCK+2
        BSR TWO
        LDB REM+1
        LDX #TCLOCK+5
        BSR TWO
        LDA CLOCKOF             ; the side at the board's lower edge has the lower clock
        EORA FLIP
        LDU #SCREEN+16*8*LINE+100+39
        TSTA
        BEQ CL22
        LDU #SCREEN+3*8*LINE+100+39
CL22    LDX #TCLOCK
        JMP PRINT2
TWO     LDA #'0-1
TW1     INCA
        SUBB #10
        BCC TW1
        ADDB #10+'0
        STD ,X
        RTS

; ==== the screen =====================================================================================================
VIDEO   LDX #$FFA8              ; task 1: the same block at $0000 and $E000, the screen's four between
        LDY #MAP1
VI1     LDA ,Y+
        STA ,X+
        CMPY #MAP1+8
        BNE VI1
        JSR WAKE
        JSR SENSE
        JSR COLOURS
        LDA #$48
        STA >$FF90
        LDX #SCREEN             ; black before it is shown
        LDA #1
        STA >TASK
        LDD #0
VI3     STD ,X++
        CMPX #SCREEN+192*LINE
        BNE VI3
        CLR >TASK
        LDD #$801E              ; graphics, a line a row; 192 lines, 160 bytes, 16 colours
        STD >$FF98
        LDD #$C000              ; the screen starts at $60000
        STB >$FF9C
        STD >$FF9D
        STB >$FF9F
        RTS
MAP1    FCB $38,$30,$31,$32,$33,$34,$35,$3F
; SENSE: A = 0 for an RGB monitor, which pulls its line at the port to ground (SM 1.4, FF22 bit 3; 5.5), 1 for a television.
SENSE   LDA >$FF23              ; the line has to be an input, however the port was left
        ANDA #$FB
        STA >$FF23
        LDB >$FF22
        ANDB #$F7
        STB >$FF22
        ORA #4
        STA >$FF23
        LDA >$FF22
        LSRA
        LSRA
        LSRA
        ANDA #1
        RTS
; COLOURS: the palette for the display A.
COLOURS LDY #PALETTE
        TSTA
        BEQ VI2A
        LEAY 16,Y
VI2A    LDA ,Y                  ; the border has the background's colour
        STA >$FF9A
        LDX #$FFB0
VI2     LDA ,Y+
        STA ,X+
        CMPX #$FFC0
        BNE VI2
        RTS
; background, light and dark square, the last move's two, dark and light of the pieces, text, clocks
PALETTE FCB $01,$35,$22,$33,$14,$00,$3F,$38,$34,$3F,$3F,$3F,$3F,$3F,$3F,$3F
        FCB $00,$35,$15,$22,$12,$00,$30,$20,$35,$30,$30,$30,$30,$30,$30,$30

; WIPE: an empty screen.
WIPE    LDA #1
        STA >TASK
        IF H6309
        LDX #ZERO
        LDY #SCREEN
        LDW #192*LINE
        TFM X,Y+
        ELSE
        LDX #SCREEN
        LDD #0
LA1     STD ,X++
        CMPX #SCREEN+192*LINE
        BNE LA1
        ENDIF
        CLR >TASK
        RTS

; LAYOUT: an empty screen, the board's border, names.
LAYOUT  BSR WIPE
        LDX #SHOWN              ; nothing of the board is on the screen
        LDA #$FF
LA2     STA ,X+
        CMPX #SHOWN+128
        BNE LA2
        LDX #TTITLE
        LDU #SCREEN+100
        JSR PRINT
        LDX #TENGINE
        LDU #SCREEN+8*LINE+100
        JSR PRINT
        LDB #7                  ; the ranks' numbers and the files' letters
LA3     PSHS B
        LDA #22
        MUL
        LDA #LINE
        PSHS B
        MUL
        ADDD #SCREEN+11*LINE+3
        TFR D,U
        PULS A                  ; 22 * rank from the top
        LDB ,S
        LDA FLIP
        BNE LA4
        LDB #7
        SUBB ,S
LA4     ADDB #'1
        STB ONECH
        LDX #ONECH
        JSR PRINT
        LDB ,S
        LDA #11
        MUL
        ADDD #SCREEN+182*LINE+12
        TFR D,U
        LDB ,S
        LDA FLIP
        BEQ LA5
        LDB #7
        SUBB ,S
LA5     ADDB #'a
        STB ONECH
        LDX #ONECH
        JSR PRINT
        PULS B
        DECB
        BPL LA3
        BSR NAMES
        JSR SHOWLEV
        JMP SHOWLST
; NAMES: who has which side.
NAMES   LDA #1                  ; the upper clock is Black's, unless the board is turned round
        EORA FLIP
        LDU #SCREEN+3*8*LINE+100+4*LINE
        BSR NAME
        LDA FLIP
        LDU #SCREEN+16*8*LINE+100+4*LINE
NAME    LDX #TFRANZ
        CMPA FRANZ
        BEQ NA1
        LDX #TYOU
        LDB FRANZ
        CMPB #2
        BNE NA1
        LDX #TSIDEW             ; both by hand
        TSTA
        BEQ NA1
        LDX #TSIDEB
NA1     JMP PRINT

; SAY: the line below the board's panel: X = the text, 20 characters.
SAY     STX SAYS
        LDU #SCREEN+21*8*LINE+100
        JMP PRINT

; PRINT: the text X (0 ends it) at U in task 1's map. U = behind it. Clobbers A, B, X, Y.
PRINT   LDA #1
        STA >TASK
PPR1     LDB ,X+
        BEQ PR9
        PSHS X
        SUBB #32
        LDA #8
        MUL
        ADDD #FONT
        TFR D,Y
        LDA #8
PPR2     PSHS A
        LDA ,Y+                 ; five dots from bit 7, three bytes of two pixels
        LDX #DOTS
        TFR A,B
        LSRB
        LSRB
        LSRB
        LSRB
        LSRB
        LSRB
        LDB B,X
        STB ,U
        TFR A,B
        LSRB
        LSRB
        LSRB
        LSRB
        ANDB #3
        LDB B,X
        STB 1,U
        LSRA
        LSRA
        ANDA #3
        LDA A,X
        STA 2,U
        LEAU LINE,U
        PULS A
        DECA
        BNE PPR2
        LEAU 3-8*LINE,U
        PULS X
        BRA PPR1
PR9     CLR >TASK
        RTS
DOTS    FCB $00,$07,$70,$77
DOTS2   FCB $00,$08,$80,$88
; PRINT2: the same, twice as high, in the brighter colour.
PRINT2  LDA #1
        STA >TASK
PT1     LDB ,X+
        BEQ PR9
        PSHS X
        SUBB #32
        LDA #8
        MUL
        ADDD #FONT
        TFR D,Y
        LDA #8
PT2     PSHS A
        LDA ,Y+
        LDX #DOTS2
        TFR A,B
        LSRB
        LSRB
        LSRB
        LSRB
        LSRB
        LSRB
        LDB B,X
        STB ,U
        STB LINE,U
        TFR A,B
        LSRB
        LSRB
        LSRB
        LSRB
        ANDB #3
        LDB B,X
        STB 1,U
        STB LINE+1,U
        LSRA
        LSRA
        ANDA #3
        LDA A,X
        STA 2,U
        STA LINE+2,U
        LEAU 2*LINE,U
        PULS A
        DECA
        BNE PT2
        LEAU 3-16*LINE,U
        PULS X
        BRA PT1

; DRAWBD: the squares that do not show what stands on them. SHOWN keeps piece and colour of every square on the screen.
DRAWBD  CLRB
DB1     STB SQUARE
        LDX #BRD                ; the piece's code, by its slot
        ABX
        LDB ,X
        LDX #CODES
        LDA B,X
        LDB SQUARE              ; the square's colour: 0 dark, 1 light, 2 more for the last move
        LSRB
        LSRB
        LSRB
        LSRB
        ADDB SQUARE
        ANDB #1
        PSHS B
        LDB SQUARE
        CMPB LASTF
        BEQ DB2
        CMPB LASTT
        BNE DB3
DB2     LDB #2
        ORB ,S
        STB ,S
DB3     PULS B
        STA PCODE
        STB COLOUR
        LSLB
        LSLB
        LSLB
        LSLB
        ORB PCODE                ; (one byte for both)
        TFR B,A
        LDX #SHOWN
        LDB SQUARE
        ABX
        CMPA ,X
        BEQ DB4
        STA ,X
        BSR DRAWSQ
DB4     LDB SQUARE
        INCB
        BITB #8
        BEQ DB1
        ADDB #8
        BPL DB1
        RTS

; DRAWSQ: the square SQUARE with the piece PCODE on COLOUR.
DRAWSQ  LDA SQUARE              ; its place
        LDB FLIP
        BNE DS1
        EORA #$70               ; White below: the eighth rank is the first row
        BRA DS2
DS1     EORA #$07
DS2     PSHS A
        LSRA
        LSRA
        LSRA
        LSRA
        LDB #22
        MUL
        ADDB #4
        LDA #LINE
        MUL
        ADDD #SCREEN+8
        TFR D,U
        PULS A
        ANDA #7
        LDB #11
        MUL
        LEAU D,U
        LDA #1
        STA >TASK
        LDA COLOUR
        LDB #16
        MUL
        ADDD #PAIRS
        TFR D,X
        LDA PCODE
        BNE DS5
        LDA ,X                  ; empty: 22 rows of 11 equal bytes
        STA PCODE
        LDB #22
DS3     EQU *
        IF H6309
        PSHS X
        LDX #PCODE
        LDW #11
        TFR U,Y
        TFM X,Y+
        PULS X
        ELSE
        PSHS B
        LDB #11
DS4     STA ,U+
        DECB
        BNE DS4
        LEAU -11,U
        PULS B
        ENDIF
        LEAU LINE,U
        DECB
        BNE DS3
        CLR >TASK
        RTS
DS5     LDY #PIECES
        LSLA
        LDY A,Y
        LDB #22
DS6     PSHS B
        LDB #5                  ; ten bytes of the screen from five of the picture, and one more
DS7     PSHS B
        LDB ,Y
        LSRB
        LSRB
        LSRB
        LSRB
        LDB B,X
        STB ,U+
        LDB ,Y+
        ANDB #15
        LDB B,X
        STB ,U+
        PULS B
        DECB
        BNE DS7
        LDB ,Y+
        LSRB
        LSRB
        LSRB
        LSRB
        LDB B,X
        STB ,U
        LEAU LINE-10,U
        PULS B
        DECB
        BNE DS6
        CLR >TASK
        RTS

; TRAP: an undefined instruction, a division by 0 or a jump to address 0: say so and offer a new game.
TRAP    INC TRAPS               ; (the tests look at it)
        LDS #STACK
        LDA #FRAMES>>8
        TFR A,DP
        CLR >TASK
        LDX #TTRAP
        JSR SAY
        LDA #1
        STA OVER
        ANDCC #$EF
        JMP ASK

TTITLE  FCC "CalcSim Chess CoCo"
        FCB 0
        IF H6309
TENGINE FCC "Franz I     (HD6309)"
        FCB 0
TNOCHIP FCC "This version needs an HD6309 processor"
        FCB 0
        ELSE
TENGINE FCC "Franz I     (68B09E)"
        FCB 0
        ENDIF
TFRANZ  FCC "Franz"
        FCB 0
TYOU    FCC "You  "
        FCB 0
TSIDEW  FCC "White"
        FCB 0
TSIDEB  FCC "Black"
        FCB 0
TYOURS  FCC "Your move           "
        FCB 0
TTHINKS FCC "Franz is thinking   "
        FCB 0
TNOMOVE FCC "Not a legal move    "
        FCB 0
TWHITE  FCC "Checkmate: 1-0      "
        FCB 0
TBLACK  FCC "Checkmate: 0-1      "
        FCB 0
TSTALE  FCC "Stalemate: draw     "
        FCB 0
TFIFTY  FCC "Fifty moves: draw   "
        FCB 0
TTHIRD  FCC "Third time: draw    "
        FCB 0
TDEAD   FCC "No mate left: draw  "
        FCB 0
TSAVED  FCC "Game saved          "
        FCB 0
TNOGAME FCC "No such game        "
        FCB 0
TNOREAD FCC "Disk error          "
        FCB 0
TFULL   FCC "The disk is full    "
        FCB 0
TPROT   FCC "Write protected     "
        FCB 0
TLOADS  FCC "Loading the game    "
        FCB 0
TSAVES  FCC "Saving the game     "
        FCB 0
TREPLAY FCC "Replaying the moves "
        FCB 0
TNODISK FCC "No disk here        "
        FCB 0
TFIGURE FCC "Say save 1 to save 9"
        FCB 0
TTRAP   FCC "Program fault. new? "
        FCB 0
TLEVEL  FCC "    s a move F1:help"
        FCB 0
TPROMPT FCC ">                   "
        FCB 0
TCURSOR FCC "_ "
        FCB 0
TSHORT  FCC "O-O"
        FCB 0
TLONG   FCC "O-O-O"
        FCB 0
TPLUS   FCC "+"
TMINUS  FCC "-"
TDEPTH  FCC "Depth               "
        FCB 0
TSCORE  FCC "Score +  0.00       "
        FCB 0
TMATE   FCC "Score: mate         "
        FCB 0
TNODES  FCC "    nodes a second  "
        FCB 0
TCLOCK  FCC "0:00:00"
        FCB 0
ZERO    FCB 0
        INCLUDE "screen.inc"
; The engine's work at the root, needed once a move, lies here: the room below the table's window is for the search.
        INCLUDE "think.asm"
        INCLUDE "roottab.asm"
PROGEND EQU *

; ---- variables ------------------------------------------------------------------------------------------------------
LISTROWS EQU 9
MAXGAME EQU 400
HASDISK RMB 2           ; $D15C: disk.asm is in its block
VARS1   EQU *
MARKED  RMB 2           ; MARK, once a game has been set up
GAMESUM RMB 2
LEVEL   RMB 2           ; ticks a move
FRANZ   RMB 1           ; Franz's side: 0 White, 1 Black, 2 neither
FLIP    RMB 1           ; 1: Black below
TRAPS   RMB 1
HOLD    RMB 1           ; 1: the line of text is not to be written over
SOUNDON RMB 1
TV      RMB 1           ; 1: the palette for a television
TOPLAY  RMB 1
STEP    RMB 1
LENGTH  RMB 1
LOUD    RMB 1
PHASEAT RMB 1
SAYS    RMB 2           ; the text shown last (the tests look at it)
OVER    RMB 1
HIDDEN  RMB 1           ; 1: the help page is shown
SAID    RMB 1           ; how the game has ended: 0 not yet, 1 stalemate, 2 White mates, 3 Black mates, 4 fifty moves, 5 third time,
                        ; 6 no mate possible
MOVER   RMB 1           ; the side to move
SINCE   RMB 2           ; TICKS when it began to think
SPENT   RMB 2
CLOCKS  RMB 8           ; ticks used, White and Black
DRAWN   RMB 2           ; TICKS when the clocks were drawn
CLOCKOF RMB 1
PLYNO1  RMB 2           ; half-moves played
UNTIL   RMB 2
LASTF   RMB 1           ; the last move
LASTT   RMB 1
MOVEW   RMB 2
WFROM   RMB 1
WTO     RMB 1
WKIND   RMB 1
COUNT   RMB 1
TEXT    RMB 9
TEXTEND RMB 2
NUM     RMB 4
REM     RMB 2
DIVISOR RMB 2
ONECH   RMB 2
CURSOR  RMB 2
HELD    RMB 1           ; the key that was down at the last look
STOPKEY RMB 1
KEYIN   RMB 1
KEYOUT  RMB 1
KEYBUF  RMB 8
TYPED   RMB 10
SQUARE  RMB 1
PCODE    RMB 1
COLOUR  RMB 1
ROWS    RMB 1           ; lines in the list
LIST    RMB 21*LISTROWS
SHOWN   RMB 128
GAME    RMB 2*MAXGAME   ; the moves
VARSEND EQU *
        IF VARSEND>$FE00
        ERROR "the program does not fit below $FE00"
        ENDIF
