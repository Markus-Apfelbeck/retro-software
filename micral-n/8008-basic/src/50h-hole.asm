* 8008 Basic: a replica of the 1974 Illinois 8008 BASIC interpreter.
* Copyright (c) 2026 the 8008 Basic authors. MIT licence, see LICENSE.
*
* 50H-HOLE: code in free bytes inside the floating point package
* (08A8-08FF hex: never used by the package).
       ORG 2216
*** NOUT: print the value in FAC on the data page with the package's
* FOUT (six digits), without the space FOUT puts after it.
NOUT   RST 1
       LLI OBUF
       CAL FOUT
       RST 1            the text ends at its space
       LLI OBUF
NOU2   LAM
       INL
       CPI 32
       JFZ NOU2
       DCL
       LMI 0
NOU3   RST 1
       LLI OBUF
       JMP OUTS
*
*
*** POWER: a ** b, the operator of p. 2, as BASCAL computes it with
* the package: EXP(b * LOG a) (LOG's domain branch for a <= 0).
* Entered from APPLY with FAC = a and H:L = b; it runs at the top level,
* as the functions need all seven call levels.
POWER  LDH
       LEL
       RST 1
       LLI PWB
       RST 3
       CAL LOG
       RST 1
       LLI PWB
       CAL FMUL
       CAL EXP
       CAL ETOP
       CAL FSTOR
       JMP APLX
