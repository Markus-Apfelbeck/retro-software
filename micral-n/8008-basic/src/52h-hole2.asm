* 8008 Basic: a replica of the 1974 Illinois 8008 BASIC interpreter.
* Copyright (c) 2026 the 8008 Basic authors. MIT licence, see LICENSE.
*
* 52H-HOLE2: code in free bytes inside the floating point package
* (16EE-16FF hex: never used by the package).
       ORG 5870
*** ISEXE: Z set if SYNA runs in EXECUTE mode.
ISEXE  RST 1
       LLI MODE
       LAM
       CPI 1
       RET
*
* HSET: D:E := H:L.
HSET   LDH
       LEL
       RET
*** FSTOR: (H:L) := FAC, 4 bytes.
FSTOR  JMP FSTO4
       ORG 5888           (the package's workspace starts here)
