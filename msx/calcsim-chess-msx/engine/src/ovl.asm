;==============================================================================
; ovl.asm - the overlay layout FOVL: code outside the program window
;
; Purpose. The program window 0100h-2FFFh holds the engine's code and its
; aligned tables, and Xaver II leaves 370 bytes of it free. Every new term and
; search option needs room there. This file places whole source files outside
; the window, in RAM that holds nothing the engine reads after it has started,
; so that the window keeps its bytes for code that has nowhere else to go.
;
; Where. ZB2's piece-free pages 4 and 12 (3400h-34FFh, 3C00h-3CFFh) carried
; the piece-square source tables PSTDAT and PST2, which only VTINIT reads,
; once, at INIT1. With FOVL the two tables travel in the pages of piece codes
; 13 and 14 instead (3D00h-3EFFh, vars.asm PSTPG1, PSTPG3: the file grows
; from 3CFFh to 3EFFh, inside the program's limit of 4000h). Those pages
; become end-game values and key bytes when INIT1 runs, so INIT1 first copies
; the two tables to the move stack (PSTCP, below; the move stack is free
; during INIT1) and VTINIT reads them there (tables.asm PSTH, PST2H). Pages 4
; and 12 are then never written by the engine: the code assembled into them
; is in place from the moment the file is loaded, on every machine (64 KB
; included) and before ENG_INIT, and runs at the window's speed (the Z80's
; timing does not depend on the address; the R800 pays its DRAM page-break
; waits wherever an instruction stream crosses a 256-byte boundary, here as
; in the window).
;
; What. Files whose routines have no ALIGN, no JR from outside and no ASSERT
; on their address: the opening book's walker (book.asm, BOOK) and the
; K+P v K bitbase's probe (kpk.asm: KPKPWN, KPKEV, SQ64F, SQ64; KPKSETB's
; macro, which cold.asm instantiates with FCOLD). The search trees are the
; default layout's node for node (the same instructions; checked by the
; harness's go, mates, kpk and api gates against Xaver II).
;==============================================================================

        ASSERT  PSTPG3 = PSTPG1 + 100h && PSTRD3 = PSTRD1 + 100h

        ORG     OVLA1                   ; 3400h-34FFh
OVLA1S:
        IF FBOOK
        INCLUDE "book.asm"
        ENDIF

;------------------------------------------------------------------------------
; PSTCP - INIT1, before VTINIT: PSTDAT and PST2 from the file (3D00h-3EFFh)
; to the move stack (PSTRD1, PSTRD3), where VTINIT reads them.
;   Clobbers: BC, DE, HL.
;------------------------------------------------------------------------------
PSTCP:  ld      hl,PSTPG1
        ld      de,PSTRD1
        ld      bc,512
        ldir
        ret
OVLA1E:
        DISPLAY "FOVL page 3400h: ", /D, OVLA1E - OVLA1S, " bytes (256)"
        ASSERT  OVLA1E <= OVLA1 + 100h, "ovl.asm: the code overflows 3400h-34FFh"

        ORG     OVLA2                   ; 3C00h-3CFFh
OVLA2S:
        IF FKPK
        INCLUDE "kpk.asm"
        ENDIF
OVLA2E:
        DISPLAY "FOVL page 3C00h: ", /D, OVLA2E - OVLA2S, " bytes (256)"
        ASSERT  OVLA2E <= OVLA2 + 100h, "ovl.asm: the code overflows 3C00h-3CFFh"
