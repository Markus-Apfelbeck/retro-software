; main.asm: the machine code of chess6309, for the test harness (no program yet).
;       asm6309.py -D H6309=0 main.asm -o build/m09.bin -s build/m09.sym
BANKS   EQU 0           ; the table: banks of 8 KB, a power of two; 0: LEO's geometry (table.asm)
TBANKS  EQU 1
QUIETT  EQU 0           ; 1: the quiescence uses the table
        INCLUDE "map.asm"
        ORG CODE
        INCLUDE "init.asm"
        INCLUDE "make.asm"
        INCLUDE "gen.asm"
        PREFIX W
ATK     EQU $10
KINGS   EQU $10
PAWNA   EQU -$11
PAWNB   EQU -$0F
PAWNBIT EQU A_WP
        INCLUDE "attack.asm"
        PREFIX B
ATK     EQU $20
KINGS   EQU $20
PAWNA   EQU $11
PAWNB   EQU $0F
PAWNBIT EQU A_BP
        INCLUDE "attack.asm"
        PREFIX
GENCAPT LDA #G_CAPT
        JMP GEN
PATCHG  RTS
        INCLUDE "eval.asm"
        INCLUDE "see.asm"
        INCLUDE "table.asm"
        INCLUDE "search.asm"
        INCLUDE "think.asm"
        INCLUDE "perft.asm"
        INCLUDE "data.inc"
CODEEND EQU *
