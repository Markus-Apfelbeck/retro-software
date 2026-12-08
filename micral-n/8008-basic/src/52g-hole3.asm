* 8008 Basic: a replica of the 1974 Illinois 8008 BASIC interpreter.
* Copyright (c) 2026 the 8008 Basic authors. MIT licence, see LICENSE.
*
* 52G-HOLE3: code in free bytes inside the floating point package
* (0D63-0D6A hex: never used by the package).
       ORG 3427
*** CURDEL: take the cursor out of the text.
CURDEL RST 2
       LDH
       LEL
       LBI 1
       JMP DELBLK
