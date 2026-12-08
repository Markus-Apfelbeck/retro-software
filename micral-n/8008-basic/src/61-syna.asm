* 8008 Basic: a replica of the 1974 Illinois 8008 BASIC interpreter.
* Copyright (c) 2026 the 8008 Basic authors. MIT licence, see LICENSE.
*
* 61-SYNA: the syntax analyser's table driver (report section 3,
* appendix B).  "A fairly small table driver routine causes new tokens
* to be input when required by a lexical analysis routine, moves the
* analyzer through the state table, manipulates the analyzer's stack,
* and invokes a set of execution routines" (p. 10).
*
* The table (62-TABLE) has the report's four entry types (pp. 27-30):
*   HEADER   TYPE (bits 7-6), QUAN (bits 5-2), FAIL (bits 1-0)
*   VALUE    one byte, compared with SYMB (type 1) or SEM (type 2)
*   CONTROL  three bytes: unparse bit, POP, push state (6 bits);
*            routine (6 bits), parse bit, execute bit; end-of-branch,
*            epsilon (reparse), next state (6 bits)
*   ERROR    one byte, the error number
* Type 0 is an unconditional branch, type 3 a special case test whose
* number is in QUAN.  FAIL 0 flows into the next HEADER, 1 is followed
* by an ERROR entry, 2 by an alternate CONTROL entry.
* A routine runs only if its bit for the current mode is set (p. 30).
*
*** SYNA: one statement from LPTR.  A = the first state: STMNT for a
* numbered statement, ST1 for an immediately executed one.  SYNAJ is
* entered by a jump, with the continuation in H:L; SYNA leaves through
* it.  SYNA runs the semantic routines through SROUT.  The package's
* functions need all seven call levels of the 8008, so a routine that
* may call them must not be called: SROUT enters it by a jump, and it
* goes back to SC5 by a jump (DESIGN-CHOICES.MD).
SYNAJ  LDH
       LEL
       LBA
       RST 1
       LLI SYRET
       LMI 104B
       INL
       LME
       INL
       LMD
       LAB
SYNA   RST 1
       LLI STATE
       LMA
       LLI TOKV
       LMI 0
       LLI PSP
       LMI PSBASE
       LLI MODE
       LBA
       LAM
       CPI 1
       JFZ SY1
       LLI ESP            EXECUTE: the expression stacks start empty
       LMI EXBASE
       LLI OSP
       LMI OPBASE
       LLI JMPF
       LMI 0
       LLI CONDF
       LMI 0
SY1    LAB
       CPI SST1
       JFZ SLOOP
       LAI SSTND          an immediate statement ends in STEND too
       CAL SPUSH
*
* THE STATE LOOP: find the state's first HEADER.
SLOOP  RST 1
       LLI STATE
       LAM
       ADA
       SUI 2
       LCA
       SHL STATAB
       LAL
       ADC
       LLA
       LAH
       ACI 0
       LHA
       LEM
       INL
       JFZ SLP1
       INH
SLP1   LDM
       RST 1
       LLI TBLL
       LME
       INL
       LMD
SHEAD  CAL STBYT          a HEADER
       LBA
       RST 1
       NDI 3
       LLI HFAIL
       LMA
       LAB
       RRC
       RRC
       NDI 17B
       LLI HQUAN
       LMA
       LAB
       NDI 300B
       JTZ SCTRL          type 0: the CONTROL follows
       CPI 300B
       JTZ SSPEC          type 3: a special case
       LLI HTYPE          100B type 1, 200B type 2
       LMA
       CAL SLEX
SVAL   RST 1
       LLI HQUAN
       LAM
       SUI 1
       JTC SFAIL
       LMA
       CAL STBYT          a VALUE
       LBA
       RST 1
       LLI HTYPE
       LAM
       CPI 100B
       JTZ SV1
       LLI SYMB           a SEM test means a code: not for names,
       LAM                functions or numbers, whose SEM is a
       CPI CID            displacement or nothing
       JTZ SVNO
       CPI CARR
       JTZ SVNO
       CPI CFN
       JTZ SVNO
       CPI CCON
       JTZ SVNO
       LLI SEM
       JMP SV2
SV1    LLI SYMB
SV2    LAM
       CPB
       JTZ SCTRL
SVNO   CAL STSK3          skip the CONTROL
       JMP SVAL
SSPEC  CAL SLEX
       RST 1
       LLI HQUAN
       LAM
       CPI 1
       JTZ SSP1
       CPI 2
       JTZ SSP2
       CAL SC3
       JMP SSP9
SSP1   CAL SC1
       JMP SSP9
SSP2   CAL SC2
SSP9   NDA
       JFZ SCTRL
       CAL STSK3
SFAIL  RST 1
       LLI HFAIL
       LAM
       NDA
       JTZ SHEAD          FAIL 0: the next HEADER
       CPI 1
       JFZ SCTRL          FAIL 2: an alternate CONTROL
       CAL STBYT          FAIL 1: an ERROR entry
       JMP ERROR
*
* A CONTROL entry.
SCTRL  CAL STBYT
       RST 1
       LLI CTL0
       LMA
       CAL STBYT
       RST 1
       LLI CTL1
       LMA
       CAL STBYT
       RST 1
       LLI CTL2
       LMA
       LLI CTL1
       LAM
       RRC
       RRC
       NDI 77B
       JTZ SC5            no routine
       LBA
       LAM
       NDI 3
       LCA                C := the parse and execute bits
       LLI CTL0
       LAM
       NDI 200B
       JTZ SC4
       LAC
       ORI 4              and the unparse bit
       LCA
SC4    LLI MODE
       LAM
       NDC
       JTZ SC5
       LAB
       JMP SROUT
SC5    RST 1
       LLI CTL2
       LAM
       NDI 100B
       JFZ SC6            epsilon move: the token stays
       LLI TOKV
       LMI 0
SC6    LLI CTL0
       LAM
       NDI 77B
       JTZ SC7
       CAL SPUSH
SC7    RST 1
       LLI CTL0
       LAM
       NDI 100B
       JTZ SC8
       CAL SPOP
       NDA
       JTZ SYNX
       JMP SC9
SC8    LLI CTL2
       LAM
       NDI 77B
       JTZ SYNX           no next state: the statement is done
SC9    RST 1
       LLI STATE
       LMA
       JMP SLOOP
SYNX   JMP SYRET+RAMLO
*
*** STBYT: A := the next table byte.  Uses D E H L.
STBYT  RST 1
       LLI TBLH
       LDM
       DCL
       LEM
       LHD
       LLE
       LAM
       INE
       JFZ STB1
       IND
STB1   RST 1
       LLI TBLL
       LME
       INL
       LMD
       RET
*** STSK3: skip three table bytes.
STSK3  RST 1
       LLI TBLL
       LAM
       ADI 3
       LMA
       INL
       LAM
       ACI 0
       LMA
       RET
*
*** SLEX: make sure there is a current token.
SLEX   RST 1
       LLI TOKV
       LAM
       NDA
       RFZ
       LMI 1
       JMP LEXI
*
*** SPUSH: push state A on the parser stack (15 deep, p. 11).
SPUSH  LBA
       RST 1
       LLI PSP
       LAM
       CPI PSTOP
       JTZ STKOV
       ADI 1
       LMA
       SUI 1
       LLA
       LHI SPG
       LMB
       RET
STKOV  LAI ERRCPX
       JMP ERROR
*** SPOP: A := the state on top of the parser stack (0 if empty).
SPOP   RST 1
       LLI PSP
       LAM
       CPI PSBASE
       JTZ SPOP0
       SUI 1
       LMA
       LLA
       LHI SPG
       LAM
       RET
SPOP0  XRA
       RET
*** STOS: A := the state on top of the parser stack, not popped.
STOS   RST 1
       LLI PSP
       LAM
       CPI PSBASE
       JTZ SPOP0
       SUI 1
       LLA
       LHI SPG
       LAM
       RET
*
*** SROUT: run semantic routine A (1-44) through the routine table.
* Most are called and return to SC5.  Those marked in JTAB are entered
* by a jump and jump to SC5 at their end: they may call the package's
* functions, which need all seven call levels (DESIGN-CHOICES.MD).
SROUT  LBA
       RRC
       RRC
       RRC
       NDI 37B
       LCA
       SHL JTAB
       LAL
       ADC
       LLA
       LAH
       ACI 0
       LHA
       LDM                D := the routine's flag byte
       LAB
       NDI 7
       LCA
       LAD
SRO2   DCC
       JTS SRO3
       RAR
       JMP SRO2
SRO3   NDI 1
       RST 1
       LLI TMP4
       LMA
       LAB
       ADA
       SUI 2
       LCA
       SHL RTAB
       LAL
       ADC
       LLA
       LAH
       ACI 0
       LHA
       LEM
       INL
       JFZ SRO1
       INH
SRO1   LDM
       RST 1
       LLI TRAMP
       LMI 104B           JMP
       INL
       LME
       INL
       LMD
       LLI TMP4
       LAM
       NDA
       JFZ TRAMP+RAMLO
       CAL TRAMP+RAMLO
       JMP SC5
* The routines entered by a jump: e3 e6 e9 e10 e11 e19 e20 e21 e22 e25
* e27 e28 e39 e40 e41 e42 (a bit for each routine number, from bit 0
* of the first byte).
JTAB   DEF 110B,16B,170B,32B,200B,7B
*
*** The special cases (type 3 headers).  A := 0 for false.
* SC1, state EXPRFCN (p. 36): in EXECUTE mode, move LPTR to the
* formula of the user function being called.
SC1    CAL ISEXE
       JTZ SC11
       XRA
       RET
SC11   CAL UFORM
       LAI 1
       RET
* SC2, state OPER: a right parenthesis that closes a parenthesis of
* the expression itself, i.e. the parser stack's top is OPER.
SC2    LLI SYMB
       LAM
       CPI CRP
       JTZ SC3N
       XRA
       RET
* SC3, state OPER: the expression may end here (the parser stack's top
* is not OPER; if it were, a right parenthesis would be missing).
SC3    CAL STOS
       CPI SOPER
       JTZ SC3F
       LAI 1
       RET
SC3F   XRA
       RET
SC3N   CAL STOS
       CPI SOPER
       JFZ SC3F
       LAI 1
       RET
