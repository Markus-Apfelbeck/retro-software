* 8008 Basic: a replica of the 1974 Illinois 8008 BASIC interpreter.
* Copyright (c) 2026 the 8008 Basic authors. MIT licence, see LICENSE.
*
* 63-LEXI: the lexical analyser LEXI and the symbol table manager
* LOOKUP (report section 4, pp. 15-19).
*
*** LEXI: the next token at LPTR.  "LEXI isolates the next non-blank
* (possibly the current) character, sets SEM ... to the ASCII code of
* the character being examined if it is not an identifier or ... to
* the variable's displacement in the symbol table if it is an
* identifier, and performs a pseudo binary search to identify the
* currently scanned symbol as one of 15 token classes" (p. 15).
* Sets SYMB, SEM, TOKF and TOKG, the token's start TOKP, and moves
* LPTR past the token.  The cursor is skipped like a blank.  A marker
* (end of the source page and so on) reads as end of line and is not
* passed.  A number is converted at once into LEXV.
LEXI   RST 7
LX1    LAM
       CPI 32
       JTZ LX2
       CPI CURS
       JFZ LX3
LX2    INL
       JFZ LX1
       INH
       JMP LX1
LX3    LDH
       LEL
       RST 1
       LLI TOKPL
       LME
       INL
       LMD
       LLI DRTY
       LAM
       NDA
       JTZ LX4
       LLI ERPL           undoing a failed parse: stop at the error
       LAM
       CPE
       JFZ LX4
       INL
       LAM
       CPD
       JTZ OSUNX
LX4    LHD
       LLE
       LAM
       CPI 129
       JTC LX20
       CPI MBOT
       JFC LXMRK          a marker: end of line, not passed
       INL                a keyword or operator key
       JFZ LX5
       INH
LX5    RST 4
       RST 1
       LLI SEM
       LMA
       LBA
       CPI TNOT
       JTC LX9            129-146: reserved words
       JTZ LXNOT
       CPI TAND
       JTZ LXAND
       CPI TOR
       JTZ LXOR
       CPI TFN
       JTC LXUNK          150-153
       JTZ LXFN
       CPI TLT
       JTC LXBIF          155-160
       JMP LXREL          161-166
LX9    CPI 137
       JTZ LXUNK
       LAI CRSW
       JMP LXSET
LXNOT  LAI CNOT
       LBI 12
       LCI 13
       JMP LXOPS
LXAND  LAI CCND
       LBI 5
       LCI 4
       JMP LXOPS
LXOR   LAI CCND
       LBI 3
       LCI 2
       JMP LXOPS
LXBIF  LAI CBIF
       LBI 7
       LCI 6
       JMP LXOPS
* The relational operators: F 7, G 6 (the report's table prints 12
* and 13; DESIGN-CHOICES.MD explains the change).
LXREL  LAI CREL
       LBI 7
       LCI 6
       JMP LXOPS
LXUNK  LAI CUNK
       JMP LXSET
LXMRK  RST 1
       LLI SEM
       LMI TEOL
       LAI CPUN
       JMP LXSET
* FN and its letter (p. 17).
LXFN   RST 7
       LAM
       CPI 65
       JTC LXUNK
       CPI 91
       JFC LXUNK
       LCA
       INL
       JFZ LXF1
       INH
LXF1   RST 4
       LBI TFN
       LEI 4
       CAL LOOKUP
       RST 1
       LLI SEM
       LMA
       LAI CFN
       JMP LXSET
* An ASCII character.
LX20   LBA
       INL
       JFZ LX21
       INH
LX21   RST 4
       RST 1
       LLI SEM
       LMB
       LAB
       CPI 65
       JTC LX22
       CPI 91
       JTC LXID           a letter
LX22   CPI 48
       JTC LX23
       CPI 58
       JTC LXNUM          a digit
LX23   CPI 46
       JTZ LXNUM          a point
       CPI 43
       JTZ LXADD
       CPI 45
       JTZ LXADD
       CPI 42
       JTZ LXMUL
       CPI 47
       JTZ LXMUL
       CPI 94
       JTZ LXPOW
       CPI CLPAR
       JTZ LXLP
       CPI CRPAR
       JTZ LXRP
       CPI CQUOT
       JTZ LXPUN
       CPI CCOMA
       JTZ LXPUN
       CPI TEOL
       JTZ LXPUN
       SUI 60             = # < > and the pairs <= >= <>: the relational
       LBI TEQ            keys' ASCII forms (DESIGN-CHOICES.MD)
       CPI 1
       JTZ LXA6           =
       LBI TNE
       CPI 35-60
       JTZ LXA6           #
       CPI 3
       JFC LXUNK
       ADI TLT            < or >
       LBA
       RST 7
       LAM
       CPI 61
       JTZ LXA5           <= >=
       SUI 62
       JFZ LXA6
       LAB
       CPI TLT
       JFZ LXA6
       LBI TNE-1          <>
LXA5   INB
       INL
       JFZ LXA4
       INH
LXA4   RST 4
LXA6   LAB
       RST 1
       LLI SEM
       LMA
       JMP LXREL
LXADD  LAI CADD
       LBI 9
       LCI 8
       JMP LXOPS
LXMUL  LAI CMUL
       LBI 11
       LCI 10
       JMP LXOPS
* The up-arrow: F 14, G 13 (the report's table prints 11 and 10).
LXPOW  LAI CMUL
       LBI 14
       LCI 13
       JMP LXOPS
LXLP   LAI CLP
       LBI 0
       LCI 14
       JMP LXOPS
LXRP   LAI CRP
       LBI 0
       LCI 0
       JMP LXOPS
LXPUN  LAI CPUN
       JMP LXSET
LXOPS  RST 1
       LLI TOKF
       LMB
       INL
       LMC
LXSET  RST 1
       LLI SYMB
       LMA
       RET
* A name: a letter, then a digit (scalar), a ( (array) or nothing.
LXID   RST 7
       LAM
       CPI CLPAR
       JTZ LXID2
       LEI 0
       SUI 48
       CPI 10
       JTC LXID1
       LCI 32
       JMP LXID4
LXID1  LCM
       JMP LXID3
LXID2  LCA
       LEI 2
LXID3  INL
       JFZ LXID5
       INH
LXID5  RST 4
LXID4  LEI 0              the type: 2 for an array
       LAC
       CPI CLPAR
       JFZ LXID6
       LEI 2
LXID6  RST 1
       LLI SEM
       LBM
       CAL LOOKUP
       RST 1
       LLI SEM
       LMA
       LAE
       NDA
       LAI CID
       JTZ LXSET
       LAI CARR
       JMP LXSET
* A number: the FP package reads it (p. 20) into LEXV; an integer of
* up to four digits goes through FLOAT instead (NFAST, 65-GLUE).
* The package's ASCII-to-FP routine stops at any character below 200B
* but not at a keyword code, so the number is copied, with a blank
* after it, to OBUF first.
LXNUM  CAL LDTP
       LEI OBUF
       LDI 0              D: the previous character
LXN1   LAM
       CPI 46
       JTZ LXN3
       CPI 69
       JTZ LXN3
       CPI 43
       JTZ LXN2
       CPI 45
       JTZ LXN2
       SUI 48
       CPI 10
       JFC LXN4
       ADI 48
       JMP LXN3
LXN2   LBA                + or -: only right after E
       LAD
       CPI 69
       LAB
       JFZ LXN4
LXN3   LDA
       LBH
       LCL
       RST 1
       LLE
       LMA
       INE
       LHB
       LLC
       INL
       JFZ LXN1
       INH
       JMP LXN1
LXN4   RST 1
       LLE
       LMI 32
       CAL NFAST          up to 4 digits: FLOAT, the same value
       JTC LXN6
       LLI FIXT
       CAL FLOAT
       RST 1
       LLI INSB
       LLM
       JMP LXN7
LXN6   RST 1
       LLI OBUF
       CAL FIN
LXN7   LAL                LPTR := the token's start + the characters read
       SUI OBUF
       LBA
       CAL LDTP
       LAL
       ADB
       LLA
       LAH
       ACI 0
       LHA
       RST 4
       RST 1
       LLI LEXV
       CAL FSTOR
       LAI CCON
       JMP LXSET
*
*** LDLP: H:L := LPTR.  LDTP: H:L := the token's start.
* (LDLP: in restart entry 7, 05-LOW.ASM.)
LDTP   RST 1
       LLI TOKPH
       LAM
       DCL
       LLM
       LHA
       RET
*** STLP: LPTR := H:L.  Keeps A.
STLP   LDH
       LEL
       RST 1
       LLI LPTL
       LME
       INL
       LMD
       RET
*
*** LOOKUP: find or insert the name B C (first and second character),
* with type E (0 scalar, 2 array, 4 user function), and return its
* displacement in A (pp. 17-18).  The hash is 8 * (letter mod 32),
* the letter being the first character, or the second after FN; the
* search is linear, and fails after 32 entries: "symbol table full".
LOOKUP LAB
       CPI TFN
       JFZ LK1
       LAC
LK1    NDI 37B
       ADA
       ADA
       ADA
       LDI 32
LK2    LLA
       LHI SYMPG
       LAM
       NDA
       JTZ LK5
       INL
       LAM
       CPB
       JFZ LK3
       INL
       LAM
       CPC
       JFZ LK3
       LAL
       SUI 2
       RET
LK3    LAL
       NDI 370B
       ADI 8
       DCD
       JFZ LK2
       LAI ERRSYM
       JMP ERROR
LK5    LAE
       ORI 1
       LMA
       INL
       LMB
       INL
       LMC
       INL                a new variable is zero
       CAL FSZERO
       LAL
       SUI 7
       RET
