* 8008 Basic: a replica of the 1974 Illinois 8008 BASIC interpreter.
* Copyright (c) 2026 the 8008 Basic authors. MIT licence, see LICENSE.
*
* 60-OS: the operating system (report section 2): master control,
* the text editor on the display buffer, BASIC and TEXT modes, the run
* monitor, immediately executable statements, input and output on the
* data page, and the error handler.
*
* The user area (14K-16K, p. 5) holds the program page and the data
* page, each starting with a beginning-of-text marker, then the
* end-of-memory marker.  The cursor @ is a character in the text.  The
* replica display card shows the memory from its base address
* (machine contract 6.1); the keyboard is polled (pp. 6-7).
*
* SYNA is always called from the top level (the polling loop, the run
* monitor, the error routine), never from a subroutine: the 8008 nests
* seven calls, and SYNA needs six of them (DESIGN-CHOICES.MD).
*
* Ports (machine contract 3.1).
KBGRP  EQU 1              INPUT GROUP OF THE KEYBOARD
DBLO   EQU 24             DISPLAY BASE, LOW BYTE
DBHI   EQU 25             DISPLAY BASE, HIGH BITS (LATCHES)
DCTL   EQU 26             DISPLAY CONTROL
* Command keys (machine contract 6.2).
KRIGHT EQU 176
KLEFT  EQU 177
KUP    EQU 178
KDOWN  EQU 179
KSUP1  EQU 180
KSDN1  EQU 181
KSUP8  EQU 182
KSDN8  EQU 183
KDEL   EQU 184
KDELL  EQU 185
KREPL  EQU 186
KRUN   EQU 192
KSTOP  EQU 193
KEXEC  EQU 194
KRSTR  EQU 195
KBASIC EQU 196
KTEXT  EQU 197
KPROG  EQU 198
KDATA  EQU 199
*
       ORG 6110           after the floating point package (17DE hex)
*** 17DE-1801 hex: the package's output routine reads past its tables
* here for some values (all with the exponents -123, -100, 103 and 126,
* a quarter of those with -128): a defect of the original
* (FP-INTERFACE.MD).  These bytes therefore hold no code of 8008 Basic
* but the state a real Datapoint 2200 leaves after loading BASCAL, so
* that such values print the same digits as on the 2200: 17DE-17FF the
* end of the tape's boot block (data left over from loading; taken from
* a live 2200's memory after loading BASCAL), 1800-1801 two blanks of
* BASCAL.
       DEF 1B,66B,377B,56B,1B,307B,24B,1B
       DEF 370B,7B,66B,377B,56B,1B,6B,3B
       DEF 370B,7B,123B,101B,44B,24B,150B,360B
       DEF 1B,2B,2B,2B,2B,43B,125B
       DEF 101B,7B,0,40B,40B
*
*** COLD: power-on.  The display is initialised as on p. 5:
* [@!!!!!!!!!!!!!!!![!!!!!!!!!!!!!!!!]
COLD   RST 1            all RAM and the user area to zero
       LLI 0
CO1    LMI 0
       INL
       JFZ CO1
       INH
       LAH
       CPI UTOP
       JFZ CO1
       LHI UPG
       LLI 0
       LMI MBOT
       INL
       LMI CURS
       LBI 16
CO2    INL
       LMI TEOL
       DCB
       JFZ CO2
       INL
       LMI MBOT
       LBI 16
CO3    INL
       LMI TEOL
       DCB
       JFZ CO3
       INL
       LMI MEOM
       RST 1
       LLI CURL
       LMI 1
       INL
       LMI UPG
       INL                DPG
       LMI 22B
       INL
       LMI UPG
       INL                EOM
       LMI 43B
       INL
       LMI UPG
       INL                PCU
       LMI 1
       INL
       LMI UPG
       INL                DB
       LMI 0
       INL
       LMI UPG
       CAL FINIT
       CAL CLRST
       XRA
       OUT DCTL
       CAL OUTDB
*
*** OSLOOP: the polling loop of the editor (p. 6).
OSLOOP RST 1
       LLI ERRF
       LMI 0
       LLI ECTX
       LMI 0
       CAL OSVIS
OSKEY  CAL KEYIN
       LBA
       CPI 32
       JTC OSLOOP
       CPI 96
       JTC OSCHR
       CPI 128
       JTC OSLOW
       CPI 129
       JTC OSLOOP
       CPI MMSG
       JTC OSCHR          the keyword and operator keys
       CPI KRIGHT
       JTZ OSRT
       CPI KLEFT
       JTZ OSLT
       CPI KUP
       JTZ OSUP
       CPI KDOWN
       JTZ OSDN
       CPI KSUP1
       JTZ OSSU1
       CPI KSDN1
       JTZ OSSD1
       CPI KSUP8
       JTZ OSSU8
       CPI KSDN8
       JTZ OSSD8
       CPI KDEL
       JTZ OSDEL
       CPI KDELL
       JTZ OSDLL
       CPI KREPL
       JTZ OSRPL
       CPI KRUN
       JTZ OSRUN
       CPI KEXEC
       JTZ OSEXE
       CPI KRSTR
       JTZ OSRST
       CPI KBASIC
       JTZ OSBAS
       CPI KTEXT
       JTZ OSTXT
       CPI KPROG
       JTZ OSPRG
       CPI KDATA
       JTZ OSDAT
       JMP OSLOOP         STOP IMMEDIATE when idle, and the reserved
*                         tape and sort keys (p. 6): nothing
OSLOW  SUI 32             lower case is stored as upper case
       LBA
*
*** A character key: insert it before the cursor, or replace the one
* after it (p. 4).  Inserting an end of line moves the cursor over it:
* in BASIC mode the line just ended is parsed (p. 6).
OSCHR  RST 1
       LLI TMP5
       LMB
       CAL EDOK
       JFZ OSLOOP
       RST 1
       LLI TMP5
       LAM
       CPI CURS
       JTZ OSLOOP         the cursor character itself cannot be typed
       LLI REPLF
       LAM
       LMI 0
       NDA
       JTZ OSC1
       CAL CURNX          REPLACE: the next character goes first
       CPI MBOT
       JFC OSC1
       LDH
       LEL
       LBI 1
       CAL DELBLK
OSC1   RST 2
       RST 1
       LLI TMP5
       LBM
       RST 2
       CAL INS1
       JTC OSLOOP
       RST 1
       LLI TMP5
       LAM
       CPI TEOL
       JFZ OSLOOP
       CAL CHKCR
       JFZ OSLOOP
       RST 2          parse the line just ended
       CAL HLDEC
       RST 6
       JMP OSPRS
*
*** EDOK: Z set if the text at the cursor may be changed: not in the
* program page while a stopped program waits for RESTART (p. 8).
EDOK   RST 1
       LLI IMMF
       LAM
       NDA
       RTZ
       CAL ONPRG
       JTC EDNO
       XRA
       RET
EDNO   LAI 1
       NDA
       RET
*** ONPRG: carry set if the cursor is in the program page.
ONPRG  RST 1
       LLI CURL
       LEM
       INL
       LDM
       LLI DPGL
       LAE
       SUM
       INL
       LAD
       SBM
       RET
*** CHKCR: Z set if a line passed by the cursor is to be parsed or
* unparsed: BASIC mode, the program page, no stopped program (p. 6).
CHKCR  RST 1
       LLI OSMOD
       LAM
       NDA
       RFZ
       LLI IMMF
       LAM
       NDA
       RFZ
       CAL ONPRG
       JFC EDNO
       XRA
       RET
*
*** Right arrow (p. 4): the cursor one character right.  Passing an end
* of line parses the line before it (p. 6).
OSRT   CAL CURNX
       CPI MBOT
       JFC OSLOOP
       LBA
       LMI CURS
       RST 2
       LMB
       CAL CURP1
       CAL STCUR
       LAB
       CPI TEOL
       JFZ OSLOOP
       CAL CHKCR
       JFZ OSLOOP
       RST 2
       CAL HLDEC
       RST 6
       JMP OSPRS
*** Left arrow (p. 4): the cursor one character left.  Passing an end
* of line unparses the line entered (p. 13).
OSLT   CAL CURPV
       CPI MBOT
       JFC OSLOOP
       LBA
       LMI CURS
       INL
       JFZ OSL1
       INH
OSL1   LMB
       CAL CURPV
       CAL STCUR
       LAB
       CPI TEOL
       JFZ OSLOOP
       CAL CHKCR
       JFZ OSLOOP
       RST 2
       RST 6
       JMP OSUNP
*** Up arrow (p. 4): to the beginning of the line, or of the previous
* line if already there (which unparses that line).
OSUP   CAL CURPV
       CPI MBOT
       JFC OSLOOP
       CPI TEOL
       JTZ OSU2
       RST 2          within the line: to its beginning
       RST 6
       CAL CURTO
       JMP OSLOOP
OSU2   RST 2
       CAL HLDEC
       RST 6
       CAL CURTO
       CAL CHKCR
       JFZ OSLOOP
       RST 2
       JMP OSUNP
*** Down arrow (p. 5): to the beginning of the next line, which parses
* the line left.
OSDN   RST 2
       CAL LNEXT
       JTC OSLOOP
       CAL CURTO
       CAL CHKCR
       JFZ OSLOOP
       RST 2
       CAL HLDEC
       RST 6
       JMP OSPRS
*** CURTO: the cursor to H:L (by taking it out and putting it back).
CURTO  LDH
       LEL
       RST 2
       LAL
       SUE
       LAH
       SBD
       JFC CT1            the place is after the cursor: it moves down
       LAE
       SUI 1
       LEA
       LAD
       SBI 0
       LDA
CT1    RST 1
       LLI TMP1
       LME
       INL
       LMD
       CAL CURDEL
       CAL LDT1
       LBI CURS
       CAL INS1
       CAL LDT1
       JMP STCUR
LDT1   RST 1
       LLI TMP1
       LAM
       INL
       LHM
       LLA
       RET
*
*** Delete the character after the cursor (p. 4).
OSDEL  CAL EDOK
       JFZ OSLOOP
       CAL CURNX
       CPI MBOT
       JFC OSLOOP
       LDH
       LEL
       LBI 1
       CAL DELBLK
       JMP OSLOOP
*** Delete the cursor's line (p. 4).  The cursor stays, at the start of
* what was the next line.
OSDLL  CAL EDOK
       JFZ OSLOOP
       RST 2
       RST 6
       CAL CURTO          the cursor to the line's start
       CAL CURP1          B := the length of the rest, end of line
       LBI 0              included
ODL1   LAM
       CPI MBOT
       JFC ODL3
       INB
       INL
       JFZ ODL2
       INH
ODL2   CPI TEOL
       JFZ ODL1
ODL3   LAB
       NDA
       JTZ OSLOOP
       CAL CURP1
       LDH
       LEL
       CAL DELBLK
       JMP OSLOOP
*** REPLACE: the next character typed replaces the one after the cursor.
OSRPL  RST 1
       LLI REPLF
       LMI 1
       JMP OSLOOP
*
*** The scroll keys move the display base by 1 or 8 lines (p. 4); the
* display then stays where it is until the cursor moves.
OSSU1  LBI 1
       JMP OSSU
OSSU8  LBI 8
OSSU   CAL LDDB
       LAH
       CPI UPG
       JFZ OSSU2
       LAL
       NDA
       JTZ OSSU0          at the top of the user area
OSSU2  CAL HLDEC
       LAH
       CPI UPG
       JFZ OSSU3
       LAL
       NDA
       JTZ OSSU4
OSSU3  RST 6
OSSU4  CAL STDB
       DCB
       JFZ OSSU
OSSU0  CAL OUTDB
       JMP OSKEY          not OSLOOP: the display stays for now
OSSD1  LBI 1
       JMP OSSD
OSSD8  LBI 8
OSSD   CAL LDDB
       CAL LNEXT
       JTC OSSU0
       CAL STDB
       DCB
       JFZ OSSD
       JMP OSSU0
*
*** BASIC and TEXT mode keys (p. 7).  Entering BASIC mode parses the
* lines before the cursor again.  Either ends a stopped program.
OSTXT  RST 1
       LLI OSMOD
       LMI 1
       LLI IMMF
       LMI 0
       JMP OSLOOP
OSBAS  RST 1
       LLI OSMOD
       LMI 0
       LLI IMMF
       LMI 0
       JMP OSRPS
*** PROGRAM PAGE and DATA PAGE keys (p. 7): the cursor goes to the
* other page, where it was last.
OSPRG  CAL ONPRG
       JTC OSLOOP
       CAL LDPCU
       CAL CURTO
       JMP OSLOOP
OSDAT  CAL ONPRG
       JFC OSLOOP
       CAL TODATA
       CAL LDDPG
       CAL STDB
       JMP OSLOOP
*** TODATA: the cursor from the program page to the data page, at the
* start of the first of its empty last lines; its place in the program
* page is kept in PCU.
TODATA RST 2
       CAL STPCU
       CAL LDEOM
TOD1   CAL HLDEC
       LAM
       CPI TEOL
       JTZ TOD1
       CPI CURS
       JTZ TOD1
       INL
       JFZ TOD2
       INH
TOD2   CPI MBOT
       JTZ CURTO
       LAM
       CPI TEOL
       JFZ CURTO
       INL
       JFZ CURTO
       INH
       JMP CURTO
*
*** RUN (p. 7): all variables to zero, the cursor out of the program,
* the display to the data page, and SYNA called line by line.  The data
* page starts empty (DESIGN-CHOICES.MD).
OSRUN  CAL ONPRG
       CTC TODATA
       CAL CURDEL
       CAL LDEOM          the data page is cleared
       LDH
       LEL
       CAL LDDPG
       INL
       JFZ ORU3
       INH
ORU3   LMI MEOM
       CAL STEOM
ORU5   LAL
       CPE
       JFZ ORU6
       LAH
       CPD
       JTZ ORU7
ORU6   INL
       JFZ ORU8
       INH
ORU8   LMI TEOL
       JMP ORU5
ORU7   CAL LDEOM
       LBI CURS
       CAL INS1
       CAL LDEOM
       CAL HLDEC
       CAL STCUR
       CAL LDDPG
       CAL STDB
       RST 1
       LLI OCOL
       LMI 0
       CAL CLRST
       LHI SYMPG
       LLI 0
       XRA
ORU4   LMA
       INL
       JFZ ORU4
       RST 1
       LLI RLPL
       LMI 1
       INL
       LMI UPG
*** RUNLP: the run monitor.  After each statement the keyboard strobe
* is checked; only STOP IMMEDIATE is recognised (p. 7).
RUNLP  RST 1
       LLI IMMF
       LMI 0
       LLI ERRF
       LMI 0
       LLI ECTX
       LMI 1
       CAL LDRLP
       CAL LDDPGC
       JFC OSEND          past the program: the end
       CAL LDRLP
       CAL STLN
       CAL LSKIP
       JTZ RUN2
       CAL LDRLP
       RST 4
       RST 1
       LLI MODE
       LMI 1
       LAI SSTMT
       SHL SYC01
       JMP SYNAJ
SYC01  RST 1
       LLI STOPF
       LAM
       NDA
       JFZ OSEND
       LLI NXTL
       LAM
       INL
       LHM
       LLA
       JMP RUN3
RUN2   CAL LDRLP
       CAL LNEXT
RUN3   CAL STRLP
       CAL OSVIS
       CAL POLLK
       JFC RUNLP
       CPI KSTOP
       JFZ RUNLP
OSSTP  RST 1            STOP IMMEDIATE: the immediate mode
       LLI IMMF
       LMI 1
       JMP OSLOOP
*** OSEND: the end of a run (STOP, END, the last line): BASIC mode;
* the parse state is built again for the program page.
OSEND  RST 1
       LLI STOPF
       LMI 0
       LLI OSMOD
       LMI 0
       JMP OSRPS
*** RESTART (p. 8): go on where the program stopped, or at the line an
* immediate statement transferred to.
OSRST  RST 1
       LLI IMMF
       LAM
       NDA
       JTZ OSLOOP
       CAL ONPRG
       CTC TODATA
       CAL LDDPG
       CAL STDB
       JMP RUNLP
*
*** EXECUTE IMMEDIATE (p. 8): the data page line at the cursor is
* parsed and executed; the cursor goes to the start of the next line.
OSEXE  CAL ONPRG
       JTC OSLOOP
       RST 2
       RST 6
       CAL STLN
       RST 2          the line must end in an end of line
       CAL LNEXT
       JFC OEX1
       LBI TEOL
       CAL INS1
       RST 2
       CAL LNEXT
OEX1   CAL CURTO
       RST 1
       LLI ECTX
       LMI 2
       LLI MODE
       LMI 1
       LLI STOPF
       LMI 0
       LLI OCOL
       LMI 0
       CAL LDLN
       CAL LSKIP
       JTZ OSLOOP
       CAL LDLN
       RST 4
       LAI SST1
       SHL SYC02
       JMP SYNAJ
SYC02  RST 1
       LLI STOPF
       LMI 0
       LLI JMPF
       LAM
       NDA
       JTZ OSLOOP
       LLI NXTL           a transfer: RESTART runs from there
       LAM
       INL
       LHM
       LLA
       CAL STRLP
       RST 1
       LLI IMMF
       LMI 1
       JMP OSLOOP
*
*** SYNL: SYNA on the line LINE, in mode B, error context C; the
* continuation in H:L.
SYNL   LDH
       LEL
       RST 1
       LLI MODE
       LMB
       LLI ECTX
       LMC
       LBD
       LCE
       CAL LDLN
       RST 4
       LHB
       LLC
       LAI SSTMT
       JMP SYNAJ
*** OSPRS: parse the line at H:L (BASIC mode, cursor crossing right).
* Blank and message lines are passed by.  If a message stands under the
* line and it is now correct, the message goes.
OSPRS  CAL STLN
       CAL LSKIP
       JTZ OSLOOP
       LBI 2
       LCI 0
       SHL SYC03
       JMP SYNL
SYC03  CAL LDLN
       CAL NXMSG
       JFZ OSLOOP
       CAL MSGDL
       JMP OSLOOP
*** OSUNP: unparse the line at H:L (cursor crossing left, p. 13),
* unless it is blank, a message, or marked wrong by a message.
OSUNP  CAL STLN
       CAL LSKIP
       JTZ OSLOOP
       CAL LDLN
       CAL NXMSG
       JTZ OSLOOP
       LBI 4
       LCI 3
       SHL SYC04
       JMP SYNL
SYC04  JMP OSLOOP
*** OSRPS: build the parse state again: the defined bits and the stacks
* are cleared, and every line before the cursor's line (or before the
* kept program cursor) is parsed.
OSRPS  LHI SYMPG
       LLI 0
ORP1   LAM
       NDI 367B
       LMA
       LAL
       ADI 8
       LLA
       JFZ ORP1
       RST 1
       LLI FSP
       LMI FSBASE
       LLI ASP
       LMI ADBASE
       LLI USP
       LMI FNBASE
       CAL ONPRG
       JTC ORP2
       CAL LDPCU
       JMP ORP3
ORP2   RST 2
ORP3   RST 6
       LDH
       LEL
       RST 1
       LLI TMP5
       LME
       INL
       LMD
       LHI UPG
       LLI 1
       CAL STRLP
ORP4   CAL LDRLP          RLP walks the lines
       LDH
       LEL
       RST 1
       LLI TMP5
       LAE
       SUM
       INL
       LAD
       SBM
       JFC OSLOOP
       CAL LDRLP
       CAL STLN
       CAL LSKIP
       JTZ ORP5
       CAL LDLN
       CAL NXMSG
       JTZ ORP5
       LBI 2
       LCI 0
       SHL ORP5
       JMP SYNL
ORP5   CAL LDRLP
       CAL LNEXT
       CAL STRLP
       JMP ORP4
*
*** ERROR: the error routine (p. 7).  A = the error number.  The
* screen goes back to the program page, "a message describing the
* error is inserted on a line following the one in which the error
* was detected, and the cursor is inserted in the program at the spot
* nearest the error" (pp. 7-8).  In PARSE mode the half-parsed line is
* first unparsed up to the error, so that it has no effect.
ERROR  LBA
       RST 1
       LLI ECTX
       LAM
       CPI 3
       JTZ ERUNP
       LLI ERRF
       LAM
       NDA
       JFZ OSLOOP         an error while handling one
       LMI 1
       LLI ERRN
       LMB
       LLI TOKV           the position: the token, or LPTR
       LAM
       NDA
       JTZ ER1
       CAL LDTP
       JMP ER2
ER1    RST 7
ER2    CAL STERP
       RST 1
       LLI ECTX
       LAM
       NDA
       JFZ ER3
       LLI DRTY           PARSE: undo the line up to the error
       LMI 1
       LBI 4
       LCI 3
       SHL OSUNX
       JMP SYNL
OSUNX  RST 1            the undo is done
       LLI DRTY
       LMI 0
       LLI ECTX
       LMI 0
ER3    LLI ECTX
       LAM
       CPI 1
       JFZ ER4
       LLI IMMF           a run: it ends; BASIC mode
       LMI 0
       LLI OSMOD
       LMI 0
ER4    CAL LDERP          the message after the error's line
       RST 6
       CAL LNEXT
       JFC ER5
       LBI TEOL           the line ends at a marker: end it
       CAL INS1
       CAL LDERP
       RST 6
       CAL LNEXT
ER5    LAM
       CPI MMSG
       JFZ ER6
       CAL MSGDL          an old message goes
       CAL LDERP
       RST 6
       CAL LNEXT
ER6    CAL MSGINS
       CAL LDERP          the cursor at the error
       CAL CURTO
       RST 1
       LLI ECTX
       LAM
       CPI 1
       JFZ OSLOOP
       JMP OSRPS          after a run the parse state is built again
ERUNP  LLI DRTY           an error while unparsing
       LAM
       NDA
       JFZ OSUNX
       JMP OSLOOP
*
*** MSGINS: insert the message line for error ERRN at H:L: the message
* marker, "ERROR n " and the text, then an end of line.
MSGINS LDH
       LEL
       RST 1
       LLI TGTL
       LME
       INL
       LMD
       LEI OBUF
       LAI MMSG
       CAL OPUT
       LBI 1              "ERROR "
       CAL MCOPY
       RST 1
       LLI ERRN
       LBM
       LCI 48
MSI1   LAB
       SUI 10
       JTC MSI2
       LBA
       INC
       JMP MSI1
MSI2   LAC
       CPI 48
       CFZ OPUT
       LAB
       ADI 48
       CAL OPUT
       LAI 32
       CAL OPUT
       LLI ERRN           the text: string ERRN + 1 of MTAB
       LBM
       INB
       CAL MCOPY
MSI6   RST 1
       LAI TEOL
       CAL OPUT
       LAE
       SUI OBUF
       LBA
       LLI TGTL
       LEM
       INL
       LDM
       CAL OPENG
       JTC MSI9
       RST 1            copy OBUF to the gap
       LLI LCNT
       LBM
       LLI TGTL
       LEM
       INL
       LDM
       LCI OBUF
MSI7   RST 1
       LLC
       LAM
       LHD
       LLE
       LMA
       INE
       JFZ MSI8
       IND
MSI8   INC
       DCB
       JFZ MSI7
MSI9   RET
* MCOPY: copy string B (from 1) of MTAB to offset E of the work page.
MCOPY  SHL MTAB
MC3    DCB
       JTZ MC5
MC4    LAM
       INL
       JFZ MC4A
       INH
MC4A   NDA
       JFZ MC4
       JMP MC3
MC5    LAM
       NDA
       RTZ
       INL
       JFZ MC5A
       INH
MC5A   LBH
       LCL
       RST 1
       CAL OPUT
       LHB
       LLC
       JMP MC5
*** MSGDL: delete the message line at H:L.  MSGDL (from OSPRS) finds it
* after the line LN.
MSGDL  LDH
       LEL
       LBI 0
MDL1   LAM
       CPI MBOT
       JFC MDL2
       INB
       INL
       JFZ MDL3
       INH
MDL3   CPI TEOL
       JFZ MDL1
MDL2   JMP DELBLK
*
*** INVAL: INPUT (p. 9): the prompt "INPUT X(2,5) > @" on the data page,
* then the typed number, converted.  A = the variable's entry; the
* target address is TGT; SUBN tells whether subscripts follow (SUBV,
* SUBC).  Only STOP IMMEDIATE is a command here; the left arrow takes
* back the last character typed.  A number that cannot be read is
* erased and typed again.
INVAL  RST 1
       LLI IVNM
       LMA
       LLI OCOL
       LAM
       NDA
       JTZ IV1
       LAI TEOL
       RST 5
IV1    LAI TINP
       RST 5
       LAI 32
       RST 5
       RST 1
       LLI IVNM
       LAM
       ADI 1
       LLA
       LHI SYMPG
       LAM
       RST 5
       RST 1
       LLI IVNM
       LAM
       ADI 2
       LLA
       LHI SYMPG
       LAM
       CPI 48
       CFC OUTCH
       RST 1
       LLI SUBN
       LAM
       NDA
       JTZ IV4
       LAI CLPAR
       RST 5
       RST 1
       LLI TMP6
       LMI 0
IV2    RST 1
       LLI TMP6
       LAM
       NDA
       JTZ IV3
       LAI CCOMA
       RST 5
IV3    RST 1
       LLI TMP6
       LAM
       ADI SUBV
       LLA
       LAM
       LLI FIXT+1
       LMA
       DCL
       LMI 0
       CAL FLOAT
       CAL NOUT
       RST 1
       LLI TMP6
       LAM
       ADI 1
       LMA
       LLI SUBC
       CPM
       JFZ IV2
       LAI CRPAR
       RST 5
IV4    LAI 32
       RST 5
       LAI 62
       RST 5
       LAI 32
       RST 5
       RST 2
       LDH
       LEL
       RST 1
       LLI INPL
       LME
       INL
       LMD
IV5    CAL KEYIN
       CPI KSTOP
       JTZ OSSTP          the run stops; RESTART asks again
       CPI TEOL
       JTZ IV7
       CPI KLEFT
       JTZ IV6
       CPI CURS
       JTZ IV5
       CPI 32
       JTC IV5
       CPI 96
       JTC IV5B
       CPI 128
       JFC IV5
       SUI 32
IV5B   RST 5
       JMP IV5
IV6    RST 2
       LDH
       LEL
       RST 1
       LLI INPL
       LAE
       CPM
       JTZ IV5
       RST 2
       CAL HLDEC
       LDH
       LEL
       LBI 1
       CAL DELBLK
       JMP IV5
IV7    RST 1
       LLI INPL
       LAM
       INL
       LHM
       LLA
IV7A   LAM
       CPI 32
       JFZ IV7B
       INL
       JFZ IV7A
       INH
       JMP IV7A
IV7B   LDH
       LEL
       RST 1
       LLI INPF           the package's errors only set BADF
       LMI 1
       LLI BADF
       LMI 0
       LHD
       LLE
       CAL FIN
       LDH
       LEL
       RST 1
       LLI BADF
       LAM
       NDA
       LHD
       LLE
       JFZ IVBAD
IV7C   LAM
       CPI 32
       JFZ IV7D
       INL
       JFZ IV7C
       INH
       JMP IV7C
IV7D   CPI CURS
       JFZ IVBAD
       RST 1
       LLI INPF
       LMI 0
       LLI TGTL
       LAM
       INL
       LHM
       LLA
       CAL FSTOR
       LAI TEOL
       RST 5
       JMP SC5            (INVAL runs at the top level: E21, E22)
IVBAD  RST 1            erase what was typed
       LLI INPF
       LMI 0
       RST 2
       LAL
       RST 1
       LLI INPL
       SUM
       JTZ IV5
       LBA
       LEM
       INL
       LDM
       CAL DELBLK
       JMP IV5
*
*** OUTCH: put A on the data page, at the cursor (p. 9).  When the user
* area is full the data page's first line goes.
OUTCH  RST 1
       LLI TMP3
       LMA
OUC1   RST 2
       RST 1
       LLI TMP3
       LBM
       RST 2
       CAL INS1
       JTC OUC3
       RST 1
       LLI TMP3
       LAM
       LLI OCOL
       CPI TEOL
       JTZ OUC2
       LAM
       ADI 1
       LMA
       RET
OUC2   LMI 0
       RET
OUC3   CAL LDDPG          full: the first line of the data page goes
       INL
       JFZ OUC4
       INH
OUC4   LDH
       LEL
       LBI 0
OUC5   LAM
       CPI TEOL
       JTZ OUC6
       CPI CURS
       JTZ MEMER
       CPI MBOT
       JFC MEMER
       INB
       INL
       JFZ OUC5
       INH
       JMP OUC5
OUC6   INB
       CAL DELBLK
       JMP OUC1
*** OUTS: put the string at H:L (in the work page, ended by 0).
OUTS   LAL
       RST 1
       LLI TMP4
       LMA
OS1    RST 1
       LLI TMP4
       LLM
       LAM
       NDA
       RTZ
       INL
       LBL
       LLI TMP4
       LMB
       RST 5
       JMP OS1
*** OSEP: before a print list item: after a comma, the next column
* that is a multiple of 16, or a new line (DESIGN-CHOICES.MD).
OSEP   RST 1
       LLI PRCNT
       LAM
       ADI 1
       LMA
       SUI 1
       RTZ
       LLI OCOL
       LAM
       CPI 48
       JFC OSEP2
OSEP1  LAI 32
       RST 5
       RST 1
       LLI OCOL
       LAM
       NDI 17B
       JFZ OSEP1
       RET
OSEP2  LAI TEOL
       JMP OUTCH
*
*** OSVIS: keep the cursor on the screen: the display base is moved
* to the cursor's line if the cursor is above it, or down if the cursor
* is more than 13 lines below it.
OSVIS  RST 2
       LDH
       LEL
       CAL LDDB
       LAE
       SUL
       LAD
       SBH
       JFC OVS1
       RST 2          the cursor is above the base
       RST 6
       CAL STDB
       JMP OUTDB
OVS1   LBI 0              count the lines from the base to the cursor
OVS2   LAL
       CPE
       JFZ OVS3
       LAH
       CPD
       JTZ OVS5
OVS3   LAM
       CPI TEOL
       JFZ OVS4
       INB
OVS4   INL
       JFZ OVS2
       INH
       JMP OVS2
OVS5   LAB                more than 13 lines down: the base moves so
       SUI 14             that the cursor is on the 11th row (the
       JTC OUTDB          screen has 16, machine contract 6.1)
       ADI 4
       LBA
       CAL LDDB
OVS6   CAL LNEXT
       DCB
       JFZ OVS6
       CAL STDB
*** OUTDB: the display base to the display card.
OUTDB  RST 1
       LLI DBL
       LAM
       OUT DBLO
       INL
       LAM
       OUT DBHI
       RET
*
*** FINDL: H:L := the line whose sequence number is D:E (p. 23: 0-999).
* The lines are searched from the top, in screen order.
FINDL  RST 1
       LLI TMP1
       LME
       INL
       LMD
       LHI UPG
       LLI 1
FL1    LAM
       CPI MBOT
       JFC FLER
       LDH
       LEL
       RST 1
       LLI TMP3
       LME
       INL
       LMD
       LHD
       LLE
FL2    LAM                blanks before the number
       CPI 32
       JTZ FL2A
       CPI CURS
       JFZ FL3
FL2A   INL
       JFZ FL2
       INH
       JMP FL2
FL3    SUI 48
       CPI 10
       JFC FL9            no number: not a program line
       LBI 0
       LCI 0
FL4    LAM
       SUI 48
       CPI 10
       JFC FL6
       LDH
       LEL
       RST 1
       LLI FLGS
       LMA
       LAC                B:C := 10 B:C + digit
       ADA
       LCA
       LAB
       ACA
       LBA
       LLI NUMV
       LMC
       INL
       LMB
       LAC
       ADA
       LCA
       LAB
       ACA
       LBA
       LAC
       ADA
       LCA
       LAB
       ACA
       LBA
       LLI NUMV
       LAC
       ADM
       LCA
       INL
       LAB
       ACM
       LBA
       LLI FLGS
       LAC
       ADM
       LCA
       LAB
       ACI 0
       LBA
       LHD
       LLE
       INL
       JFZ FL4
       INH
       JMP FL4
FL6    RST 1
       LLI TMP1
       LAC
       CPM
       JFZ FL8
       INL
       LAB
       CPM
       JFZ FL8
       LLI TMP3           found
       LAM
       INL
       LHM
       LLA
       RET
FL8    RST 1
       LLI TMP3
       LAM
       INL
       LHM
       LLA
FL9    CAL LNEXT
       JFC FL1
FLER   LAI ERRLIN
       JMP ERROR
*
*** The text primitives.
* INS1: insert byte B at H:L (a gap of one, OPENG).  Carry set if the
* user area is full.
INS1   LDH
       LEL
       RST 1
       LLI INSB
       LMB
       LBI 1
       CAL OPENG
       RTC
       RST 1
       LLI INSB
       LBM
       LLI NUMV
       LEM
       INL
       LDM
       LHD
       LLE
       LMB
       NDA
       RET
INFUL  LAI 377B
       ADI 1
       RET
* OPENG: open a gap of B bytes at D:E.  Carry set if there is no room.
OPENG  RST 1
       LLI NUMV
       LME
       INL
       LMD
       LLI LCNT
       LMB
       CAL ROOM
       JTC INFUL
       RST 1
       LLI NUMV
       LEM
       INL
       LDM
       CAL LDEOM          copy down from the end, B places up
OPG1   LCM
       LAL
       ADB
       LLA
       JTC OPG4           (the new place is on the next page)
       LMC
OPG5   SUB
       LLA
       CPE
       JTZ OPG6
OPG2   SUI 1              H:L := H:L - 1
       LLA
       JFC OPG1
       DCH
       JMP OPG1
OPG4   INH
       LMC
       DCH
       JMP OPG5
OPG6   LAH                the place itself has moved: done
       CPD
       LAL
       JFZ OPG2
OPG3   RST 1
       LLI FLGS
       LMI 0
       CAL PTADJ
       NDA
       RET
* DELBLK: delete B bytes at D:E (B > 0).
DELBLK RST 1
       LLI NUMV
       LME
       INL
       LMD
       LLI LCNT
       LMB
       LHD
       LLE
DB1    LAL
       ADB
       LLA
       LAH
       ACI 0
       LHA
       LCM
       LAL
       SUB
       LLA
       LAH
       SBI 0
       LHA
       LMC
       LAC
       CPI MEOM
       JTZ DB2
       INL
       JFZ DB1
       INH
       JMP DB1
DB2    INL
       JFZ DB3
       INH
DB3    LMI TEOL
       DCB
       JFZ DB2
       RST 1
       LLI FLGS
       LMI 1
*** PTADJ: after an insert (FLGS 0) or a delete (FLGS 1) of LCNT bytes
* at NUMV, move the pointers into the user area that follow it.  A
* pointer at the place itself moves on an insert, except the display
* base and the input start.
PTADJ  RST 1
       LLI PTIX
       LMI 0
PTA1   RST 1
       LLI PTIX
       LAM
       ADI 2
       LMA
       SUI 2
       LCA
       SHL PTAB
       LAL
       ADC
       LLA
       LAH
       ACI 0
       LHA
       LAM
       NDA
       RTZ
       LBA                B := the pointer's offset
       INL
       JFZ PTA2
       INH
PTA2   LCM                C := 1 for the strict ones
       RST 1
       LLB
       LEM
       INL
       LDM                D:E := the pointer
       LLI NUMV           compare with the place
       LAE
       SUM
       INL
       LAD
       SBM
       JTC PTA1           before it: stays
       LLI NUMV
       LAE
       CPM
       JFZ PTA3
       INL
       LAD
       CPM
       JFZ PTA3
       LLI FLGS           at the place
       LAM
       NDA
       JFZ PTA1
       LAC
       NDA
       JFZ PTA1
PTA3   LLI FLGS
       LAM
       NDA
       JFZ PTA5
       LLI LCNT           insert: + LCNT
       LAE
       ADM
       LEA
       LAD
       ACI 0
       LDA
       JMP PTA6
PTA5   LLI NUMV           delete: - LCNT, but not below the place
       LAM
       LLI LCNT
       ADM
       LCA
       LLI NUMV+1
       LAM
       ACI 0
       LLA
       LAE
       SUC
       LAD
       SBL
       JTC PTA7
       RST 1
       LLI LCNT
       LAE
       SUM
       LEA
       LAD
       SBI 0
       LDA
       JMP PTA6
PTA7   RST 1
       LLI NUMV
       LEM
       INL
       LDM
PTA6   RST 1
       LLB
       LME
       INL
       LMD
       JMP PTA1
PTAB   DEF CURL,0,DPGL,0,EOML,0,PCUL,0,DBL,1,RLPL,0,ERPL,0,INPL,1,0
*
*** The line primitives.
* LSTART: H:L := the start of the line holding H:L (after the end of
* line or marker before it).
LSTART CAL HLDEC
LS1    LAM
       CPI TEOL
       JTZ LS2
       CPI MBOT
       JFC LS2
       CAL HLDEC
       JMP LS1
LS2    INL
       RFZ
       INH
       RET
* LNEXT: H:L := the start of the line after the one at H:L; carry set
* (and H:L at the marker) if a marker ends the line instead.  A marker
* at H:L itself is passed first.
LNEXT  LAM
       CPI MBOT
       JTZ LN2
LN1    LAM
       CPI TEOL
       JTZ LN3
       CPI MBOT
       JFC INFUL
LN2    INL
       JFZ LN1
       INH
       JMP LN1
LN3    INL
       JFZ LN4
       INH
LN4    NDA
       RET
*
* LSKIP: Z set if the line at H:L is blank or a message line.
LSKIP  LAM
       CPI MMSG
       RTZ
LQ1    LAM
       CPI 32
       JTZ LQ2
       CPI CURS
       JTZ LQ2
       CPI TEOL
       RTZ
       CPI MBOT
       JFC LQ3
       LAI 1
       NDA
       RET
LQ2    INL
       JFZ LQ1
       INH
       JMP LQ1
LQ3    XRA
       RET
*
* CURNX: H:L := the cursor + 1 and A := the character there.  CURPV:
* the same before the cursor.  CURP1: H:L := the cursor + 1.
CURNX  CAL CURP1
       LAM
       RET
CURP1  RST 2
       INL
       RFZ
       INH
       RET
CURPV  RST 2
       CAL HLDEC
       LAM
       RET
* LDDPGC: compare H:L with the data page marker; carry set if below.
LDDPGC LDH
       LEL
       RST 1
       LLI DPGL
       LAE
       SUM
       INL
       LAD
       SBM
       RET
* Pointer loads (H:L := pointer) and stores (pointer := H:L).
* (LDCUR LDDPG LDEOM LDPCU LDDB LDRLP LDERP: in the restart entries,
* 05-LOW.ASM.)
LDLN   LAI LINEL
LDPTR  RST 1
       LLA
       LAM
       INL
       LHM
       LLA
       RET
*** KEYIN: wait for a key (the keyboard strobe, p. 7).  A := its code.
KEYIN  LAI 1
       INP KBGRP
       RAR
       JFC KEYIN
       LAI 0
       INP KBGRP
       RET
*** POLLK: carry set and A := the key, if one waits.
POLLK  LAI 1
       INP KBGRP
       RAR
       RFC
       LAI 0
       INP KBGRP
       RET
*
* Pointer stores (pointer := H:L), STPTR below.
STERP  LAI ERPL
       JMP STPTR
STEOM  LAI EOML
       JMP STPTR
* (STCUR STPCU STDB STRLP: in free ranges of the package
* and page 0.)
STLN   LAI LINEL
STPTR  LDH
       LEL
       RST 1
       LLA
       LME
       INL
       LMD
       LHD
       LLE
       RET
