* SCELBAL: the memory layout AS PRINTED (book 1976, Math and Strings Supplements 1977).
* Used to check src/core.asm, src/math.asm and src/strings.asm against every printed byte.
* The user-supplied addresses (printed as ttt or blank) are not compared; they are 0 here.
MSORG    EQU 24000B           50 000  Math Supplement as printed (pages 50-54)
MSPAGE   EQU 50B
SSORG    EQU 21000B           42 000  Strings Supplement as printed (pages 42-54)
SSPAGE   EQU 42B
SSBUFL   EQU 41B                      program buffer limit as the Strings patch prints it (12 221)
USROUT   EQU 0
USRIN    EQU 0
SAVE     EQU 0
LOAD     EQU 0
UDEFX    EQU 0
UDF1     EQU 0
UDF2     EQU 0
UDF3     EQU 0
UDF4     EQU 0
