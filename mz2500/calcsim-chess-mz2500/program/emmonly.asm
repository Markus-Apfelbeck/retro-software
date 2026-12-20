; emmonly.asm: emm.asm on its own, for test harnesses that drive the engine alone: the same bytes as in the program
        DEVICE  NOSLOT64K
        INCLUDE "emm.asm"
        SAVEBIN "../build/emm.bin", 0DC00h, EMEND - 0DC00h
