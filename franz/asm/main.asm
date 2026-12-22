; main.asm: the machine code of franz, for the test harness (no program yet).
;       asm6309.py -D H6309=0 -D BANKS=0 -D QUIETT=0 -D EXACT=0 main.asm -o m0.bin -s m0.sym
; H6309   1: the HD6309 form, 0: the form for the 68B09E
; BANKS   the table: banks of 8 KB, a power of two up to 32; 0: LEO's geometry (table.asm)
; QUIETT  1: the quiescence uses the table
; EXACT   1: the evaluation blended over 24 phases by MULD (the HD6309 form only)
PROGRAM EQU 0           ; 1: the engine calls the program while it thinks (coco.asm)
        INCLUDE "engine.asm"
        INCLUDE "perft.asm"
IMGEND  EQU *
        IF *>WINDOW
        ERROR "the code runs into the table's window"
        ENDIF
        ORG $E000               ; (in the program: behind it, program.asm)
        INCLUDE "roottab.asm"
