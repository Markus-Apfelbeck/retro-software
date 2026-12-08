* 8008 Basic: a replica of the 1974 Illinois 8008 BASIC interpreter.
* Copyright (c) 2026 the 8008 Basic authors. MIT licence, see LICENSE.
*
* 05-LOW: page 0.  The cold start entry, then code that fits below
* the floating point package (0200 hex).
       ORG 0
       JMP COLD           cold start: INIT is level 0, RST 0
* The rest of each 8-byte restart entry holds a pointer load
* (H:L := the pointer, LDPTR in 60-OS.ASM).
LDDPG  LAI DPGL
       JMP LDPTR
* RST 1: H := the work page.  The restart entries are free (the machine
* contract's interrupt levels 1-7 are never raised), so RST 1 serves as
* a one-byte call for the most common instruction of the program.
       ORG 8
       LHI WPG
       RET
LDEOM  LAI EOML
       JMP LDPTR
* RST 2-7: one-byte calls of the routines called most often.
* RST 2: H:L := the cursor.  HSET: D:E := H:L.
       ORG 16
LDCUR  LAI CURL
       JMP LDPTR
HSET   LDH
       LEL
       RET
       ORG 24
       JMP FMOVE
LDPCU  LAI PCUL
       JMP LDPTR
       ORG 32
       JMP STLP
LDDB   LAI DBL
       JMP LDPTR
       ORG 40
       JMP OUTCH
LDRLP  LAI RLPL
       JMP LDPTR
       ORG 48
       JMP LSTART
LDERP  LAI ERPL
       JMP LDPTR
* RST 7: H:L := LEXI's pointer LPTR.
       ORG 56
LDLP   RST 1
       LLI LPTH
       LAM
       DCL
       LLM
       LHA
       RET
       ORG 64
*
* The messages: the word ERROR, then the error messages in the order
* of their numbers.  The report numbers the syntax errors err 1 - err
* 17 in its state diagrams (appendix C) but gives no texts; these
* texts, and the run-time errors
* from 18 on, are the replica's (DESIGN-CHOICES.MD).  "SYMBOL TABLE
* FULL" is the report's (p. 18).  Keyword codes stand for their words;
* the display draws them as text.
MTAB   DEF 'ERROR ',0
       DEF 'NO LINE NUMBER',0
       DEF 'NO STATEMENT',0
       DEF 'BAD STATEMENT',0
       DEF 'NO VARIABLE',0
       DEF '= MISSING',0
       DEF 'BAD SYMBOL',0
       DEF 'NO NUMBER',0
       DEF 'EXTRA SYMBOL',0
       DEF TTO,' MISSING',0
       DEF '?',0
       DEF 'BAD ',TINP,0
       DEF 'NO ARRAY',0
       DEF 'BAD ',TDIM,0
       DEF 'NO ',TFN,0
       DEF '() MISSING',0
       DEF 'NO PARAMETER',0
       DEF ') MISSING',0
       DEF 'TOO LARGE',0
       DEF 'DIVIDE BY 0',0
       DEF 'OUT OF RANGE',0
       DEF 'BAD NUMBER',0
       DEF 'SYMBOL TABLE FULL',0
       DEF 'MEMORY FULL',0
       DEF TDIM,' TWICE',0
       DEF 'NO ',TDIM,0
       DEF 'BAD SUBSCRIPT',0
       DEF 'NO ',TDEF,0
       DEF 'TOO COMPLEX',0
       DEF TFOR,'/',TNEXT,0
       DEF TFOR,' TOO DEEP',0
       DEF 'NO SUCH LINE',0
       DEF TGOSB,' TOO DEEP',0
       DEF 'NO ',TGOSB,0
       DEF TFN,' TOO DEEP',0
       DEF TDEF,' TWICE',0
       DEF 'BAD ARGUMENT',0
       DEF 'TOO SMALL',0
*
*** FTEST: A := 0 if the stored value at H:L is zero, 1 if positive,
* 377B if negative; the flags as for A.  A mantissa's high byte is zero
* only for zero (a normalised one has bits 7 and 6 different).
FTEST  INL
       LAM
       DCL
       NDA
       RTZ
       LAI 1
       RFS
       LAI 377B
       NDA
       RET
*
*** FSZERO: store zero (exponent 200B, mantissa 0) at H:L; H:L moves on
* by 4.
FSZERO LMI 200B
       INL
       XRA
       LMA
       INL
       LMA
       INL
       LMA
       INL
       RET
*
*
* ROOM: carry set unless B more bytes fit between the end-of-memory
* marker and the arrays.
ROOM   RST 1
       LLI EOML
       LAM
       LLI HEAPL
       SUM
       LEA
       LLI EOMH
       LAM
       LLI HEAPH
       SBM
       LDA
       JFC INFUL
       LAE
       ADB
       LAD
       ACI 0
       JFS INFUL
       NDA
       RET
*** Small helpers (60-OS).  HLDEC: H:L := H:L - 1.
HLDEC  LAL
       SUI 1
       LLA
       RFC
       DCH
       RET
* Pointer store (pointer := H:L), STPTR in 60-OS.ASM.
STRLP  LAI RLPL
       JMP STPTR
