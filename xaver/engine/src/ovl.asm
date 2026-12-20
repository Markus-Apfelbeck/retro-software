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

; ---- R-A: the PST source pages, code in place from the file on ----

        ORG     OVLA1                   ; 3400h-34FFh
OVLA1S:
        IF FBOOK
        INCLUDE "book.asm"
        ENDIF
OVLA1E:
        DISPLAY "FOVL 3400h: ", /D, OVLA1E - OVLA1S, " of 256 bytes"
        ASSERT  OVLA1E <= OVLA1 + 100h, "ovl.asm: the code overflows 3400h-34FFh"

        ORG     OVLA2                   ; 3C00h-3CFFh
OVLA2S:
        IF FKPK
        INCLUDE "kpk.asm"
        ENDIF
OVLA2E:
        DISPLAY "FOVL 3C00h: ", /D, OVLA2E - OVLA2S, " of 256 bytes"
        ASSERT  OVLA2E <= OVLA2 + 100h, "ovl.asm: the code overflows 3C00h-3CFFh"

; ---- R-U: the undo space above the search's reach (vars.asm OVLU), code copied by INIT1 ----
;
; The chunks travel in ZB2 halves that VTINIT or ZINIT overwrite (the lower half of
; piece code 6's page, and code 15's page, 3F00h-3FFFh: the file ends at 3FFFh). Each is
; assembled with DISP at its run address, end to end from OVLU, and holds whole routines,
; so no instruction and no fall-through crosses a chunk.

        MACRO   OVLCHUNK at, run        ; a chunk in the file at 'at', run from 'run'
        ORG     at
        DISP    run
        ENDM

        OVLCHUNK ZB2 + 0F00h, OVLU      ; chunk U0, 256 bytes in the file
OVLU0S:
        IF MACH != 2
PVWALK: PVWALKB
        ENDIF
INSUF:  INSUFB
        IF FMVG && MACH = 2
MVROOM: MVROOMB                         ; (the 128K: PVWALK's place is free here)
        ENDIF
        IF FUST
;------------------------------------------------------------------------------
; MAKEC, UNMAKEC (FUST): MAKE and UNMAKE for the callers outside the search, which keep no balanced stack between the
; two (the root, the PV walk, the legal moves, perft, the game's moves). The record lies behind UNDOP as it would on
; the stack. In: HL = the move entry. Clobber what MAKE and UNMAKE clobber.
;------------------------------------------------------------------------------
MAKEC:  ex      de,hl
        UPUSH
        ex      de,hl
        call    MAKE
        ld      hl,(MCAP)
        push    hl
        ld      hl,0
        add     hl,sp
        ld      de,(UNDOP)
        push    de
        ld      bc,UNDLEN
        ldir
        pop     de                      ; (HL = the stack above the record)
        ld      sp,hl
        ld      hl,16
        add     hl,de
        ld      (UNDOP),hl
        ret
UNMAKEC:
        pop     ix
        ex      de,hl                   ; DE = the entry
        ld      hl,-UNDLEN
        add     hl,sp
        ld      sp,hl                   ; room for the record
        push    de
        ex      de,hl
        ld      hl,(UNDOP)
        ld      bc,-16
        add     hl,bc
        ld      (UNDOP),hl
        ld      bc,UNDLEN
        ldir
        pop     hl
        push    ix
        jp      UNMAKE
        ENDIF
OVLU0E:
        ENT
        ASSERT  OVLU0E - OVLU0S <= 256, "ovl.asm: chunk U0 overflows its 256 bytes"

        OVLCHUNK ZB2 + 600h, OVLU0E     ; chunk U1, the lower half of code 6's page
OVLU1S:
ENG_STATE:
        ENGSTATEB
OVLU1E:
        ENT
        ASSERT  OVLU1E - OVLU1S <= 128, "ovl.asm: chunk U1 overflows its 128 bytes"
        DISPLAY "FOVL OVLU: ", /D, OVLU1E - OVLU, " of ", /D, OVLUE - OVLU, " bytes"
        ASSERT  OVLU1E <= OVLUE, "ovl.asm: the code overflows OVLU-OVLUE"
        IF FSEEF

        OVLCHUNK ZB2 + 700h, OVLU1E     ; chunk U2, the lower half of code 7's page
OVLU2S:
;------------------------------------------------------------------------------
; SEEX - the sign of the capture at MVCUR by exchange, often without the exchange (FSEEF)
;
; Both callers want the sign alone, and both have just heard from ATTOPP that the square is defended, with HL at
; the defender it found. That defender bounds the exchange: the least valuable one, which the enemy uses, costs no
; more, so after "he takes" the mover's side keeps at most victim - attacker + defender. Below zero the capture
; loses whatever follows. Else, and when the defender is the king (H = ATKH; his value bounds nothing), SEE.
; Half of the exchanges end here (52 % on the go set); SEE is 3,970 T a call.
;   In:       ATTOPP's HL; MVCUR.   Out: S set: the capture loses.   Clobbers: what SEE does.
;------------------------------------------------------------------------------
SEEX:   ld      a,h
        cp      BRDH
        jp      nz,SEE
        ld      a,(hl)
        or      8                       ; SEEVS
        ld      l,a
        inc     h
        ld      b,(hl)                  ; B = the defender's value
        ld      hl,(MVCUR)
        ld      c,(hl)
        inc     l
        ld      l,(hl)
        ld      h,BRDH
        ld      a,(hl)
        or      8
        ld      e,a                     ; E = the victim's place in SEEVS
        ld      l,c
        ld      a,(hl)
        or      8
        ld      l,a
        inc     h
        ld      a,(hl)
        ld      l,e
        sub     (hl)                    ; A = attacker - victim (above 0: the callers' rank test)
        ld      c,a
        ld      a,b
        cp      c
        jp      nc,SEE
        sbc     a,a                     ; S: negative
        ret
OVLU2E:
        ENT
        ASSERT  OVLU2E - OVLU2S <= 128 && OVLU2E <= OVLUE, "ovl.asm: chunk U2"
        DISPLAY "FOVL OVLU with U2: ", /D, OVLU2E - OVLU, " of ", /D, OVLUE - OVLU, " bytes"
        ENDIF

;------------------------------------------------------------------------------
; OVLCP - INIT1, before VTINIT: PSTDAT and PST2 from the file (3D00h-3EFFh) to
; the move stack (PSTRD1, PSTRD3), where VTINIT reads them, and the chunks
; U0, U1 to OVLU. Runs in place, in the lower half of code 5's page, which
; VTINIT overwrites afterwards (it is called once, by INIT1).
;   Clobbers: BC, DE, HL.
;------------------------------------------------------------------------------
        ORG     ZB2 + 500h
OVLCP:  ld      hl,PSTPG1
        ld      de,PSTRD1
        ld      bc,512
        ldir
        ld      hl,ZB2 + 0F00h          ; U0
        ld      de,OVLU
        ld      bc,OVLU0E - OVLU0S
        ldir
        IF OVLU1E > OVLU1S
        ld      hl,ZB2 + 600h           ; U1, after U0 (DE)
        ld      bc,OVLU1E - OVLU1S
        ldir
        ENDIF
        IF FSEEF
        ld      hl,ZB2 + 700h           ; U2
        ld      bc,OVLU2E - OVLU2S
        ldir
        ENDIF
        ret
        ASSERT  $ <= ZB2 + 580h
