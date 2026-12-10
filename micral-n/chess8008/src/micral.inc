.------------------------------------------------------------------------------------------------
. THE MICRAL N: page 0, the console on the replica display card and keyboard, the clock.
. The machine (8008 Basic machine contract 1.2): an Intel 8008 at 500 kHz, 16K of RAM loaded
. before power-on, INIT (level 0) = RST 0 at power-on; the real-time clock on level 7 (RST 7,
. 0038H) every 10 ms while level 7 is enabled (OUT 23, bit 7) and unmasked (DMS; MAS masks).
. The display card shows 16 rows of 64 characters from the display base (OUT 24 low, OUT 25
. high) out of system RAM, a Signetics 2513 (upper case; 5CH ends a row, 81H-AFH are not drawn
. as characters); the keyboard: INP 1 with A = 1, bit 0 = a key is waiting; INP 1 with A = 0,
. the key's code (END OF LINE 5CH; LEFT 0B1H; DELETE CHARACTER 0B8H).
.------------------------------------------------------------------------------------------------
        ORG     0
COLD    JMP     START           ; INIT: power-on and the console's INI key
        ORG     38H
        JMP     RTCH            ; level 7: the clock (only while KEYIN waits)
        ORG     40H
PG0RAM  DS      0A8H            ; 40H-0E7H: the killers and the start block (2026 edition)
SCROWS  EQU     16
SCCOLS  EQU     64
. console cells (page CONPG, from CONB)
CWIN    EQU     CONB+0          ; 0 dialogue, 1 board
CROW    EQU     CONB+1          ; the cursor of the window in use
CCOL    EQU     CONB+2
CLEFT   EQU     CONB+3          ; its first column
CRIGHT  EQU     CONB+4          ; its last column + 1
SVROW   EQU     CONB+5          ; the other window's cursor
SVCOL   EQU     CONB+6
CHAR    EQU     CONB+7          ; the character in transfer
KSB     EQU     CONB+8          ; the caller's B C D E L (SAVEALL; its H on the save page)
KSC     EQU     CONB+9
KSD     EQU     CONB+10
KSE     EQU     CONB+11
KSL     EQU     CONB+12
CURC    EQU     CONB+13         ; the character under the cursor
TFR10   EQU     CONB+14         ; the clock: 10 ms ticks to 1/60 s (6 per 10)
RTCEN   EQU     CONB+15         ; OUT 23 while KEYIN waits: 81H with the clock, 01H without
DIGP    EQU     CONB+16         ; the digit stack of the decimal printers (2026)
DIGB    EQU     CONB+17         ; 12 bytes
CONEND  EQU     CONB+29
        ASSERT  HI(CONB) = HI(CONEND),"the console cells on one page"
. SAVEALL: B C D E H L kept for the caller (A changed). The 8008 reaches memory only through H:L,
. so H is stored on a page of its own at offset L (SVPG), and L in a cell; RESTALL reads L back,
. then H from SVPG at that offset. A is not changed by RESTALL.
SAVEALL MACRO
        LAH
        LH      SVPG
        LMA
        LAL
        LH      CONPG
        LL      LO(KSL)
        LMA
        LL      LO(KSB)
        LMB
        LL      LO(KSC)
        LMC
        LL      LO(KSD)
        LMD
        LL      LO(KSE)
        LME
        ENDM
RESTALL MACRO
        LH      CONPG
        LL      LO(KSB)
        LBM
        LL      LO(KSC)
        LCM
        LL      LO(KSD)
        LDM
        LL      LO(KSE)
        LEM
        LL      LO(KSL)
        LLM
        LH      SVPG
        LHM
        ENDM

. CINIT: the display at SCRN, the screen blank, both windows' cursors home, the dialogue in use
CINIT   SAVEALL
        LA      LO(SCRN)
        OUT     24
        LA      HI(SCRN)
        OUT     25              ; (latches the base)
        XRA
        OUT     26              ; no end-of-line marks, not blanked
        LH      HI(SCRN)
        LL      0
CI1     LMI     ' '
        INL
        JFZ     CI1
        INH
        LAH
        CP      HI(SCRN)+4
        JFZ     CI1
        LH      CONPG
        LL      LO(CWIN)
        LMI     0
        LL      LO(CROW)
        LMI     0
        LL      LO(CCOL)
        LMI     WDL
        LL      LO(CLEFT)
        LMI     WDL
        LL      LO(CRIGHT)
        LMI     SCCOLS
        LL      LO(SVROW)
        LMI     0
        LL      LO(SVCOL)
        LMI     0
        RESTALL
        RET

. WINB / WIND: the board window / the dialogue window in use (cursors swapped); A changed
WINB    SAVEALL
        LH      CONPG
        LL      LO(CWIN)
        LAM
        ORA
        JFZ     WSAME
        LMI     1
        CALL    WSWAP
        LL      LO(CLEFT)
        LMI     0
        LL      LO(CRIGHT)
        LMI     WDL-1
        LL      LO(CROW)        ; the board is drawn from the top row
        LMI     0
        LL      LO(CCOL)
        LMI     0
WSAME   RESTALL
        RET
WIND    SAVEALL
        LH      CONPG
        LL      LO(CWIN)
        LAM
        ORA
        JTZ     WSAME
        LMI     0
        CALL    WSWAP
        LL      LO(CLEFT)
        LMI     WDL
        LL      LO(CRIGHT)
        LMI     SCCOLS
        JMP     WSAME
WSWAP   LL      LO(CROW)        ; swap CROW/CCOL with SVROW/SVCOL
        LAM
        LL      LO(SVROW)
        LBM
        LMA
        LL      LO(CROW)
        LMB
        LL      LO(CCOL)
        LAM
        LL      LO(SVCOL)
        LBM
        LMA
        LL      LO(CCOL)
        LMB
        RET

. WH1: print B (the 1979 routine at H09BF: MOV A,B / JMP 0C24H). Every register kept; A = B.
WH1     SAVEALL
        LAB
        CALL    PUTC
        RESTALL
        LAB
        RET
. CROUT: a new line (the Poly-88 monitor's 038DH: MVI A,0DH / JMP 007FH). A = 0DH.
CROUT   SAVEALL
        LA      015
        CALL    PUTC
        RESTALL
        LA      015
        RET

. PUTC: the character in A into the window in use (all registers changed)
PUTC    LH      CONPG
        CP      015
        JTZ     PNL
        CP      014
        JTZ     PCLR
        CP      0177
        JTZ     PRUB
        CP      '\'             ; the card's end-of-line code: shown as /
        JFZ     PU1
        LA      '/'
PU1     CP      80H             ; codes the card draws as keywords or not at all: a blank
        JTC     PU2
        LA      ' '
PU2     LL      LO(CHAR)
        LMA
        LBA                     ; B: the character
        LL      LO(CCOL)
        LAM
        LL      LO(CRIGHT)
        CPM
        JFC     PWRAP
PPUT    LCA                     ; C: the column
        LL      LO(CROW)
        LDM                     ; D: the row
        CALL    SCADR           ; H:L at the cell
        LMB
        LH      CONPG
        LL      LO(CCOL)
        INC
        LMC
        RET
PWRAP   CALL    PNL             ; past the window's right edge: a new line first
        LH      CONPG
        LL      LO(CHAR)
        LBM
        LL      LO(CCOL)
        LAM
        JMP     PPUT
PNL     LL      LO(CLEFT)       ; new line: to the left edge, one row down
        LAM
        LL      LO(CCOL)
        LMA
        LL      LO(CROW)
        LAM
        AD      1
        LMA
        CP      SCROWS
        RFZ
        LMI     SCROWS-1        ; past the last row: the dialogue moves up, the board wraps
        LL      LO(CWIN)
        LAM
        ORA
        JTZ     SCROLL
        LL      LO(CROW)
        LMI     0
        RET
PRUB    LL      LO(CCOL)        ; rubout: one column back, a blank there
        LAM
        LL      LO(CLEFT)
        CPM
        RTZ
        LL      LO(CCOL)
        SU      1
        LMA
        LCA
        LL      LO(CROW)
        LDM
        CALL    SCADR
        LMI     ' '
        RET
PCLR    LD      0               ; clear the window, the cursor to its top left
PCL1    LH      CONPG
        LL      LO(CLEFT)
        LCM
        CALL    CLRLN
        IND
        LAD
        CP      SCROWS
        JFZ     PCL1
        LH      CONPG
        LL      LO(CROW)
        LMI     0
        LL      LO(CLEFT)
        LAM
        LL      LO(CCOL)
        LMA
        RET
. CLRLN: row D from column C to the window's right edge blank
CLRLN   LH      CONPG
        LL      LO(CRIGHT)
        LBM
        CALL    SCADR
CL1     LAC
        CPB
        RFC
        LMI     ' '
        INL
        INC
        JMP     CL1
. SCROLL: the dialogue window's rows 1-15 to 0-14, row 15 blank
SCROLL  LD      0
SC1     LH      CONPG
        LL      LO(CLEFT)
        LCM
SC2     IND                     ; row D+1's cell to row D, column C
        CALL    SCADR
        LBM
        DCD
        CALL    SCADR
        LMB
        INC
        LH      CONPG
        LL      LO(CRIGHT)
        LAC
        CPM
        JFZ     SC2
        IND
        LAD
        CP      SCROWS-1
        JFZ     SC1
        LH      CONPG
        LL      LO(CLEFT)
        LCM
        LD      SCROWS-1
        JMP     CLRLN
. SCADR: H:L = the screen cell of row D, column C (A changed): SCRN + 64 D + C
SCADR   LAD
        RRC
        RRC
        ND      3FH
        AD      HI(SCRN)
        LHA
        LAD
        RRC
        RRC
        ND      0C0H
        ADC
        LLA
        RET

. KEYIN: the next key into A, with a cursor (_) at the window's cursor while it waits. END OF
. LINE comes as CR (015), LEFT as RUBOUT (0177); other keys above 7FH are ignored. Every other
. register kept. While it waits, the clock runs (RTCEN = 81H): RTCH counts TIMER.
KEYIN   SAVEALL
        LH      CONPG           ; the cursor: the character under it kept
        LL      LO(CCOL)
        LCM
        LL      LO(CROW)
        LDM
        CALL    SCADR
        LAM
        LH      CONPG
        LL      LO(CURC)
        LMA
        CALL    SCADR
        LMI     '_'
KI0     LH      CONPG
        LL      LO(RTCEN)
        LAM
        OUT     23              ; level 7 enabled (or not), the watch-dog lamp out
        DMS
KI1     LA      1               ; (RTCH can come between any two of these: it keeps A, sets Z)
        INP     1
        ND      1
        JTZ     KI1
        MAS
        LA      1
        OUT     23              ; level 7 disabled
        XRA
        INP     1               ; the key (reading clears the strobe)
        CP      5CH             ; END OF LINE
        JFZ     KI2
        LA      015
KI2     CP      0B1H            ; LEFT (the host's Backspace: LEFT, DELETE CHARACTER)
        JFZ     KI3
        LA      0177
KI3     CP      80H
        JFC     KI0             ; another command key: ignored
        LBA
        LH      CONPG           ; the cursor off
        LL      LO(CCOL)
        LCM
        LL      LO(CROW)
        LDM
        CALL    SCADR
        LAB
        LH      CONPG
        LL      LO(CHAR)
        LMA
        LL      LO(CURC)
        LAM
        CALL    SCADR
        LMA
        LH      CONPG
        LL      LO(CHAR)
        LAM
        RESTALL
        RET

. RTCH: level 7, every 10 ms while KEYIN waits. TIMER counts 1/60 s (the Poly-88 monitor's unit):
. 6 counts every 10 ticks. B, H:L and the flags changed (KEYIN's wait keeps nothing there); A kept;
. it returns with Z set, so a KI1 test it interrupted is made again.
RTCH    LBA
        LH      CONPG
        LL      LO(TFR10)
        LAM
        AD      6
        CP      10
        JTC     RT1
        SU      10
        LMA
        LH      HI(TIMER)
        LL      LO(TIMER)
        LAM
        AD      1
        LMA
        LL      LO(TIMER)+1
        LAM
        AC      0
        LMA
        JMP     RT2
RT1     LMA
RT2     XRA
        LAB
        REI
