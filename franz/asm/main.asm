; main.asm: the machine code of franz, for the test harness (no program yet).
;       asm6309.py -D H6309=0 -D BANKS=0 -D QUIETT=0 -D EXACT=0 main.asm -o m0.bin -s m0.sym
; H6309   1: the HD6309 form, 0: the form for the 68B09E
; BANKS   the table: banks of 8 KB, a power of two up to 32; 0: LEO's geometry (table.asm)
; QUIETT  1: the quiescence uses the table
; EXACT   1: the evaluation blended over 24 phases by MULD (the HD6309 form only)
TBANKS  EQU BANKS+(BANKS==0)
        IF EXACT>H6309
        ERROR "EXACT needs the HD6309"
        ENDIF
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
ENEMY   EQU $20
FIRST   EQU $10
UP      EQU 16
RANK7   EQU $60
        INCLUDE "genc.asm"
        PREFIX B
ATK     EQU $20
KINGS   EQU $20
PAWNA   EQU $11
PAWNB   EQU $0F
PAWNBIT EQU A_BP
        INCLUDE "attack.asm"
ENEMY   EQU $10
FIRST   EQU $20
UP      EQU -16
RANK7   EQU $20
        INCLUDE "genc.asm"
        PREFIX
; GENCAPT: the captures and queenings of the side to move.
GENCAPT LDA <BLACKTM
        BNE GCB
        JMP W_GENC
GCB     JMP B_GENC
; PATCHG: the slot B has got the piece A (its code, CODES): its copies in the two generators jump to the piece's routines.
; Keeps B, U, Y.
PATCHG  PSHS D,U,Y
        ANDA #7
        LSLA                    ; 2 * kind
        PSHS A
        LDU #W_CTAB
        LDY #W_COPER
        SUBB #$10
        BITB #$10
        BEQ PA1
        LDU #B_CTAB
        LDY #B_COPER
        SUBB #$10
PA1     CMPA #2                 ; a pawn's copy branches to its own part, any other starts with LDB >PL
        PSHS CC
        LDU A,U
        LDA #W_CSIZE
        MUL
        LEAY D,Y
        STU ,Y
        LDD #$F600+PL/256
        PULS CC
        BNE PA1A
        LDD #$2000+W_CJMP+1
PA1A    STD -W_CJMP-1,Y
        LDA 2,S                 ; the slot
        SUBA #$10
        LDB #QSIZE
        MUL
        TFR D,Y
        LEAY QOPER,Y
        LDA 2,S
        CMPA #$20               ; the end of White's list lies between
        BLO PA3
        LEAY QJ16-QJ0-16*QSIZE,Y
PA3     EQU *
        LDA 1,S                 ; the code: its history
        LDB #128
        MUL
        ADDD #HIST
        STD QOHIST-QOPER,Y
        LDX #QTAB
        LDB ,S+
        LDA ,S
        CMPA #9                 ; Black's pawn has its own
        BNE PA2
        CLRB
PA2     LDU B,X
        STU ,Y
        PULS D,U,Y,PC
        INCLUDE "genquiet.asm"
        INCLUDE "evade.asm"
        INCLUDE "eval.asm"
        INCLUDE "see.asm"
        INCLUDE "table.asm"
        INCLUDE "quick.asm"
        INCLUDE "search.asm"
        INCLUDE "think.asm"
        INCLUDE "roottab.asm"
        INCLUDE "perft.asm"
        INCLUDE "data.inc"
CODEEND EQU *
