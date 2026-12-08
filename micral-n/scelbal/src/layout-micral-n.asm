* SCELBAL: the memory layout of this build for a 16 K Micral N (a project choice; LAYOUT in README.md).
*   00        the glue (src/glue-micral-n.asm)
*   01-32     the core as printed (S ch. 12)
*   33-54     the program buffer (the core's own limit at 12 222)
*   55-56     the core's DIM routines as printed; 57 their arrays
*   60-64     the Math Supplement, printed for 50-54: moved by 10 (octal) pages
*   65-77     the Strings Supplement, printed for 42-54: moved by 23 (octal) pages
*             (65 strings symbol table, 66-67 strings storage, 70 its work page, 71-77 its routines)
* Moving a supplement changes the page bytes the supplement marks ** or $$; src/math.asm and
* src/strings.asm write them with the symbols below.
MSORG    EQU 30000B           60 000
MSPAGE   EQU 60B
SSORG    EQU 32400B           65 000
SSPAGE   EQU 65B
SSBUFL   EQU 54B                      the Strings patch at 12 221 keeps the core's limit, 054
* user functions: no routine of their own in this build; they end in the core's FA error
UDEFX    EQU 03572B           07 172  FAERR (the core's UDF vector at 07 074)
UDF1     EQU 03572B           07 172  FAERR (the Math Supplement's UDF(1)-UDF(4))
UDF2     EQU 03572B
UDF3     EQU 03572B
UDF4     EQU 03572B
