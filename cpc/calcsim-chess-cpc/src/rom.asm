; rom.asm - the first of CalcSim Chess CPC's four expansion ROMs: a background ROM that adds the command |CHESS (SOFT968, section 10).
; It takes no memory and does nothing until the command comes. Then it copies the program (main.asm with FROMROM 1) into RAM and has the firmware
; start it like any program: BASIC and what was in memory are gone, as after RUN". The program finds the other three ROMs itself.
        DEVICE  NOSLOT64K
STARTPR EQU     0BD16h                  ; MC START PROGRAM: C = the ROMs' state, HL = the start; does not come back
        ORG     0C000h
        DB      1,1,0,3                 ; a background ROM, mark 1, version 0, modification 3
        DW      NAMES
        JP      POWERUP
        JP      CHESS
NAMES:  DB      "CALCSIM CHES","S" + 80h ; the power-up entry: a name with a space, which BASIC cannot call
        DB      "CHES","S" + 80h
        DB      0
POWERUP: scf                            ; DE and HL as they came: no memory taken
        ret
CHESS:  ld      hl,PROGRAM
        ld      de,8100h
        ld      bc,PROGEND - PROGRAM
        ldir
        ld      hl,8100h
        ld      c,0FFh                  ; a program in RAM, all ROMs off
        jp      STARTPR
PROGRAM: INCBIN "../build/PROGRAM.BIN"
PROGEND:
        ASSERT  $ <= 0FFFFh
        DS      10000h - $,0FFh
        SAVEBIN "../build/ROM1.BIN",0C000h,4000h
