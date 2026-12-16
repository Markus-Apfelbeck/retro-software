.------------------------------------------------------------------------------------------------
. SOFT STACK. The 2200 has a 16-word stack of return addresses (RM p. 3-3) and no memory stack.
. A routine that can be re-entered through the move generator's recursion keeps its return
. address on a stack in memory instead: CALL SENTER at its entry moves the return address from
. the PC stack to memory, JMP SRET (or JTZ SRET ...) returns through it. Two pages, SSHI and SSLO,
. hold the high and low bytes at the same index; the index is the BETA set's register E, which
. nothing else uses, so SENTER and SRET leave the ALPHA registers and flags untouched (the
. ALPHA/BETA sets each have their own flags, RM p. 3-1). SPSHM/SPOPM move one byte (the mailbox
. cell MBOX) to and from the same stack, as the 8080's PUSH PSW / POP PSW did.
.------------------------------------------------------------------------------------------------
SENTER  DIX
        BETA
        POP                     ; H:L = the address after CALL SENTER
        LBH
        LCL
        POP                     ; H:L = the routine's return address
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
        LHB
        LLC
        PUSH
        ALPHA
        EIX
        RET
SRET    DIX
        BETA
        LAE
        SU      1
        LEA
        LLA
        LH      SSLO
        LBM
        LH      SSHI
        LHM
        LLB
        PUSH
        ALPHA
        EIX
        RET
. SPSHM: push the byte in MBOX onto the soft stack (its pointer is register E of the BETA set).
SPSHM   DIX
        BETA                    ; push the byte in MBOX
        LH      HI(MBOX)
        LL      LO(MBOX)
        LAM
        LH      SSLO
        LLE
        LMA
        LAE
        AD      1
        LEA
        ALPHA
        EIX
        RET
. SPOPM: pop a byte from the soft stack into MBOX.
SPOPM   DIX
        BETA                    ; pop a byte into MBOX
        LAE
        SU      1
        LEA
        LLA
        LH      SSLO
        LAM
        LH      HI(MBOX)
        LL      LO(MBOX)
        LMA
        ALPHA
        EIX
        RET
. SINIT: the soft stack empty (BETA's E = SSBASE).
SINIT   DIX
        BETA                    ; the soft stack empty
        LE      SSBASE
        ALPHA
        EIX
        RET

.------------------------------------------------------------------------------------------------
. CONSOLE. The screen (RM Part 7): 12 lines of 80; a character is written at the cursor (COM2
. column, COM3 line) with EX WRITE when write ready (status bit 0) is set, and the refresh scan
. stores it when it reaches that cell, so single characters go at about 60 a second and a run in
. scan order at about 12,000 a second (RM p. 7-1). The program keeps a copy of the screen in
. memory (SHADOW: line r at page SHPG + r/2, offset 128 * (r mod 2)); printing changes the copy
. and marks the changed columns of a line (DLO, DHI); FLUSH writes the marked cells in scan order
. with a stride of 6 cells, which keeps pace with the scan (six passes, about six frames).
. Two windows: the board (columns 0 to WDL-2) and the dialogue (columns WDL-79), each with its own
. cursor; the dialogue window moves its lines up when it is full (SCROLL).
. The keyboard (RM Part 6): status bit 1 = a key is ready; EX DATA, INPUT reads it.
. All console work runs in the BETA register set (register E excepted, the soft stack's), so the
. callers' registers stay as the Poly-88 monitor kept them: WH1 prints B and returns with A = B.
.------------------------------------------------------------------------------------------------
STRIDE  EQU     6
. console cells (page CONPG)
CWIN    EQU     CONB+0     ; 0 dialogue, 1 board
CROW    EQU     CONB+1     ; the cursor of the window in use
CCOL    EQU     CONB+2
CLEFT   EQU     CONB+3     ; its first column
CRIGHT  EQU     CONB+4     ; its last column + 1
SVROW   EQU     CONB+5     ; the other window's cursor
SVCOL   EQU     CONB+6
CHAR    EQU     CONB+7     ; the character in transfer
FPASS   EQU     CONB+8     ; FLUSH's pass
DLO     EQU     CONB+16    ; 12 bytes: first marked column of each line (0FFH none)
DHI     EQU     CONB+32    ; 12 bytes: last marked column + 1 (0 none)

. CINIT: the screen and the copy blank, both windows' cursors home, the dialogue window in use
CINIT   DIX
        BETA
        LB      0
CI1     LAB                     ; for every line: the copy blank, marked whole
        SRC
        ND      07FH
        AD      SHPG
        LHA
        LAB
        SRC
        ND      080H
        LLA
        LC      80
CI2     LMI     ' '
        LAL
        AD      1
        LLA
        LAC
        SU      1
        LCA
        JFZ     CI2
        LH      CONPG
        LA      LO(DLO)
        ADB
        LLA
        LMI     0
        LA      LO(DHI)
        ADB
        LLA
        LMI     80
        LAB
        AD      1
        LBA
        CP      12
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
        LMI     80
        LL      LO(SVROW)
        LMI     0
        LL      LO(SVCOL)
        LMI     0
        ALPHA
        EIX
        JMP     FLUSH

. WINB / WIND: the board window / the dialogue window in use (cursors swapped)
WINB    DIX
        BETA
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
        LL      LO(CROW)        ; the board is drawn from the top line
        LMI     0
        LL      LO(CCOL)
        LMI     0
WSAME   ALPHA
        EIX
        RET
WIND    DIX
        BETA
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
        LMI     80
        ALPHA
        EIX
        RET
WSWAP   LL      LO(CROW)        ; (beta) swap CROW/CCOL with SVROW/SVCOL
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
WH1     PUSH                    ; the caller's H:L onto the PC stack
        LH      HI(CHAR)
        LL      LO(CHAR)
        LMB
        DIX
        BETA
        LH      HI(CHAR)
        LL      LO(CHAR)
        LAM
        CALL    PUTC
        ALPHA
        EIX
        POP
        LAB
        RET
. CROUT: a new line (the Poly-88 monitor's 038DH: MVI A,0DH / JMP 007FH). A = 0DH.
CROUT   PUSH
        DIX
        BETA
        LA      015
        CALL    PUTC
        ALPHA
        EIX
        POP
        LA      015
        RET

. PUTC (beta): the character in A into the window in use
PUTC    LH      CONPG
        CP      015
        JTZ     PNL
        CP      014
        JTZ     PCLR
        CP      0177
        JTZ     PRUB
        LBA                     ; B: the character
        LL      LO(CCOL)
        LAM
        LL      LO(CRIGHT)
        CPM
        JFC     PWRAP
PPUT    LCA                     ; C: the column
        LL      LO(CROW)
        LDM                     ; D: the line
        CALL    SHADR           ; H:L at the copy's cell
        LAM
        CPB
        JTZ     PNEXT           ; unchanged: no write needed
        LMB
        CALL    MARK
PNEXT   LH      CONPG
        LL      LO(CCOL)
        LAC
        AD      1
        LMA
        RET
PWRAP   CALL    PNL             ; past the window's right edge: a new line first
        LH      CONPG
        LL      LO(CHAR)
        LBM
        LL      LO(CCOL)
        LAM
        JMP     PPUT
PNL     LL      LO(CLEFT)       ; new line: to the left edge, one line down
        LAM
        LL      LO(CCOL)
        LMA
        LL      LO(CROW)
        LAM
        AD      1
        LMA
        CP      12
        RFZ
        LMI     11              ; past the last line: the dialogue moves up, the board wraps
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
        CALL    SHADR
        LMI     ' '
        JMP     MARK
PCLR    LD      0               ; clear the window, the cursor to its top left
PCL1    LH      CONPG
        LL      LO(CLEFT)
        LCM
        CALL    CLRLN
        LAD
        AD      1
        LDA
        CP      12
        JFZ     PCL1
        LH      CONPG
        LL      LO(CROW)
        LMI     0
        LL      LO(CLEFT)
        LAM
        LL      LO(CCOL)
        LMA
        RET
. CLRLN (beta): line D from column C to the window's right edge blank in the copy, marked
CLRLN   LH      CONPG
        LL      LO(CRIGHT)
        LBM
CL1     LAC
        CPB
        RFC
        CALL    SHADR
        LAM
        CP      ' '
        JTZ     CL2
        LMI     ' '
        CALL    MARK
CL2     LAC
        AD      1
        LCA
        JMP     CL1
. SCROLL (beta): the dialogue window's lines 1-11 to 0-10, line 11 blank
SCROLL  LD      0
SC1     LH      CONPG
        LL      LO(CLEFT)
        LCM
SC2     LAD                     ; copy line D+1 to line D, column C
        AD      1
        LDA
        CALL    SHADR
        LBM
        LAD
        SU      1
        LDA
        CALL    SHADR
        LAM
        CPB
        JTZ     SC3
        LMB
        CALL    MARK
SC3     LH      CONPG
        LL      LO(CRIGHT)
        LAC
        AD      1
        LCA
        CPM
        JFZ     SC2
        LAD
        AD      1
        LDA
        CP      11
        JFZ     SC1
        LH      CONPG
        LL      LO(CLEFT)
        LCM
        LD      11
        JMP     CLRLN
. SHADR (beta): H:L = the copy's cell of line D, column C (A changed)
SHADR   LAD
        SRC
        LLA                     ; bit 7 of L = D's bit 0 (the half page)
        ND      07FH
        AD      SHPG
        LHA
        LAL
        ND      080H
        ORC
        LLA
        RET
. MARK (beta): line D, column C changed: widen the line's marked range (H:L changed)
MARK    LH      CONPG
        LA      LO(DLO)
        ADD
        LLA
        LAC
        CPM
        JFC     MRK1
        LMA
MRK1     LA      LO(DHI)
        ADD
        LLA
        LAC
        AD      1
        CPM
        RTC
        LMA
        RET

. FLUSH: the marked cells to the screen, in scan order (all in beta: the caller's registers kept)
FLUSH   DIX
        BETA
        LA      0341
        EX      ADR
        LH      CONPG
        LL      LO(FPASS)
        LMI     0
FL1     LB      0               ; B: the line
FL2     LH      CONPG
        LL      LO(FPASS)
        LDM                     ; D: the pass
        LA      LO(DLO)
        ADB
        LLA
        LAM
        ADD                     ; the first column of this pass (none when DLO = 0FFH)
        JTC     FL5
        LCA                     ; C: the column
        LA      LO(DHI)
        ADB
        LLA
        LDM                     ; D: the end column
        LAC
        CPD
        JFC     FL5
        LAB
        EX      COM3
        LAB                     ; H:L at the copy's cell of line B, column C
        SRC
        LLA
        ND      07FH
        AD      SHPG
        LHA
        LAL
        ND      080H
        ORC
        LLA
FL3     LAC                     ; column, wait for write ready, write
        EX      COM2
FL4     TICKWIN
        INPUT
        ND      1
        JTZ     FL4
        LAM
        EX      WRITE
        LAC
        AD      STRIDE
        LCA
        LAL
        AD      STRIDE
        LLA
        LAC
        CPD
        JTC     FL3
FL5     LAB
        AD      1
        LBA
        CP      12
        JFZ     FL2
        LH      CONPG
        LL      LO(FPASS)
        LAM
        AD      1
        LMA
        CP      STRIDE
        JTC     FL1
        LB      0               ; every line clean
FL6     LH      CONPG
        LA      LO(DLO)
        ADB
        LLA
        LMI     0FFH
        LA      LO(DHI)
        ADB
        LLA
        LMI     0
        LAB
        AD      1
        LBA
        CP      12
        JFZ     FL6
        ALPHA
        EIX
        RET

. KEYIN: the screen brought up to date, the cursor shown at the window's cursor, then the next
. key's code (Table 6-1) into A; BACKSPACE (010) comes as RUBOUT (0177). Alpha H:L changed.
KEYIN   CALL    FLUSH
        DIX
        BETA
        LA      0341
        EX      ADR
KI1     TICKWIN
        INPUT                   ; write ready before the control word
        ND      1
        JTZ     KI1
        LH      CONPG
        LL      LO(CROW)
        LAM
        EX      COM3
        LL      LO(CCOL)
        LAM
        EX      COM2
        LA      020             ; the cursor on
        EX      COM1
KI2     TICKWIN
        INPUT
        ND      2
        JTZ     KI2
        EX      DATA
        INPUT
        LBA
        EX      STATUS
        LA      0               ; the cursor off
        EX      COM1
        LAB
        CP      010
        JFZ     KI3
        LA      0177
KI3     LH      HI(CHAR)
        LL      LO(CHAR)
        LMA
        ALPHA
        EIX
        LH      HI(CHAR)
        LL      LO(CHAR)
        LAM
        RET
