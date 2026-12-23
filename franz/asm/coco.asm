; coco.asm: CalcSim Chess CoCo: the engine Franz with its program for the Tandy Color Computer 3.
;       asm6309.py -D H6309=1 -D BANKS=0 -D QUIETT=0 -D EXACT=0 coco.asm -o coco1.bin -s coco1.sym; tools/mkcart.py makes the cartridge.
; H6309 1: for a machine whose 68B09E has been replaced by an HD6309; 0: for the machine as sold (it runs on both).
PROGRAM EQU 1
        INCLUDE "engine.asm"
        INCLUDE "program.asm"
