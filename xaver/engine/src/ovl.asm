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
        IF FOVM
SETEND: SETENDB                         ; (makemove.asm)
        ENDIF
        IF FNOV && FNET = 2
        MODULE  NX
        NXPREP                          ; (xnetzx.asm, xnetzz.asm)
        IF NZONES = 2
        NXLMAN
        NXUSUAL
        IF FROW
        NXWEP
        ENDIF
        ENDIF
        ENDMODULE
        ENDIF
        IF N48
        MODULE  NX
        X48P
        IF N48M && !N48Z
        X48T
        ENDIF
        ENDMODULE
        ENDIF
        IF FTUN && N48
        IF !FNWH
        NALPHAB                         ; (netev.asm)
        ENDIF
        ENDIF
OVLA1E:
        DISPLAY "FOVL 3400h: ", /D, OVLA1E - OVLA1S, " of 256 bytes"
        ASSERT  OVLA1E <= OVLA1 + 100h, "ovl.asm: the code overflows 3400h-34FFh"

        ORG     OVLA2                   ; 3C00h-3CFFh
OVLA2S:
        IF FKPK
        INCLUDE "kpk.asm"
        ENDIF
        IF FRTP && FRTF
        INCLUDE "rtab.asm"
        ENDIF
        IF FRTP && FRTB
        INCLUDE "rtb.asm"
        ENDIF
        IF FCKR && MACH = 2
        EVFTB                           ; (search.asm)
        ENDIF
        IF FNOV && FNET = 2
        MODULE  NX
        IF NZONES = 2
        NXANEW                          ; (xnetzz.asm)
        NXPRODT
        ELSE
        NXREFR                          ; (xnetzx.asm)
        ENDIF
        ENDMODULE
        ENDIF
        IF N48
        MODULE  NX
        X48V
        IF N48Y
        X48Q
        ENDIF
        ENDMODULE
        ENDIF
        IF N48M && !N48Z
        NSAMEB                          ; (netev.asm)
        ENDIF
        IF FTUN && N48
        NBETAB                          ; (netev.asm)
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

; (N48: ZB2's pages are the network's; the chunks travel behind INIT1's in the move stack.)
        IF N48Z                         ; (in place from the tape on)
OVF     EQU     OVLU
OVFL    EQU     OVLU0E
OVFC    EQU     N48B + 200h
        ELSEIF N48
OVF     EQU     N48B + 600h
OVFL    EQU     N48B + 700h
        IF N48M
OVFC    EQU     N48B + 200h             ; (the API's cells lie at + 800h then)
        ELSE
OVFC    EQU     N48B + 800h
        ENDIF
        ELSE
OVF     EQU     ZB2 + 0F00h
OVFL    EQU     ZB2 + 600h
OVFC    EQU     ZB2 + 500h
        ENDIF
        MACRO   OVLCHUNK at, run        ; a chunk in the file at 'at', run from 'run'
        ORG     at
        DISP    run
        ENDM

        OVLCHUNK OVF, OVLU      ; chunk U0, 256 bytes in the file
OVLU0S:
        IF MACH != 2
PVWALK: PVWALKB
        ENDIF
INSUF:  INSUFB
        IF FMVG && MACH = 2
MVROOM: MVROOMB                         ; (the 128K: PVWALK's place is free here)
        ENDIF
        IF FUST
        IF FZKP
UNDREC  EQU UNDLEN + 4                  ; FZKP: the caller's key behind the record
        ELSE
UNDREC  EQU UNDLEN
        ENDIF
;------------------------------------------------------------------------------
; MAKEC, UNMAKEC (FUST): MAKE and UNMAKE for the callers outside the search, which keep no balanced stack between the
; two (the root, the PV walk, the legal moves, perft, the game's moves). The record lies behind UNDOP as it would on
; the stack. In: HL = the move entry. Clobber what MAKE and UNMAKE clobber.
;------------------------------------------------------------------------------
MAKEC:  ex      de,hl
        IF FZKP
        push    de
        call    ZKPUT                   ; FZKP: MAKE reads the key there
        pop     de
        ld      hl,(ZK)
        push    hl
        ld      hl,(ZK+2)
        push    hl
        ENDIF
        UPUSH
        ex      de,hl
        call    MAKE
        ld      hl,(MCAP)
        push    hl
        ld      hl,0
        add     hl,sp
        ld      de,(UNDOP)
        push    de
        ld      bc,UNDREC
        ldir
        pop     de                      ; (HL = the stack above the record)
        ld      sp,hl
        ld      hl,16
        add     hl,de
        ld      (UNDOP),hl
        ret
UNMAKEC:
        IF !FZKP                        ; (FZKP: the return address stays above the record)
        pop     ix
        ENDIF
        ex      de,hl                   ; DE = the entry
        ld      hl,-UNDREC
        add     hl,sp
        ld      sp,hl                   ; room for the record
        push    de
        ex      de,hl
        ld      hl,(UNDOP)
        ld      bc,-16
        add     hl,bc
        ld      (UNDOP),hl
        ld      bc,UNDREC
        ldir
        pop     hl
        IF FZKP
        call    UNMAKE
        pop     hl
        ld      (ZK+2),hl
        pop     hl
        ld      (ZK),hl
        ret
        ELSE
        push    ix
        jp      UNMAKE
        ENDIF
        ENDIF
OVLU0E:
        ENT
OVL0FREE:                               ; (NCACH: ovn.asm)
        ASSERT  OVLU0E - OVLU0S <= 256, "ovl.asm: chunk U0 overflows its 256 bytes"

        OVLCHUNK OVFL, OVLU0E     ; chunk U1, the lower half of code 6's page
OVLU1S:
ENG_STATE:
        ENGSTATEB
OVLU1E:
        ENT
        ASSERT  OVLU1E - OVLU1S <= 128, "ovl.asm: chunk U1 overflows its 128 bytes"
        DISPLAY "FOVL OVLU: ", /D, OVLU1E - OVLU, " of ", /D, OVLUE - OVLU, " bytes"
        ASSERT  OVLU1E <= OVLUE, "ovl.asm: the code overflows OVLU-OVLUE"
        IF FCKR && MACH != 2

        IF N48Z
        OVLCHUNK OVLU1E, OVLU1E
        ELSEIF N48
        OVLCHUNK OVFL + 80h, OVLU1E
        ELSE
        OVLCHUNK ZB2 + 700h, OVLU1E     ; the lower half of code 7's page
        ENDIF
OVLU2S:
        CKSTB
OVLU2E:
        ENT
        ASSERT  OVLU2E - OVLU2S <= 128 && OVLU2E <= OVLUE, "ovl.asm: CKST"
        ENDIF
        IF FSEEF && MACH = 2

        OVLCHUNK ZB2 + 700h, OVLU1E     ; chunk U2, the lower half of code 7's page
OVLU2S:
        SEEXB
        IF FRIN
MVREST: MVRESTB                         ; (from genc.asm's gap)
        ENDIF
OVLU2E:
        ENT
        ASSERT  OVLU2E - OVLU2S <= 128 && OVLU2E <= OVLUE, "ovl.asm: chunk U2"
        DISPLAY "FOVL OVLU with U2: ", /D, OVLU2E - OVLU, " of ", /D, OVLUE - OVLU, " bytes"
        IF FPKX && !FNOV

        OVLCHUNK ZB2 + 900h, OVLU2E     ; chunk U3, the lower half of code 9's page
OVLU3S:
        PICKR
OVLU3E:
        ENT
        ASSERT  OVLU3E - OVLU3S <= 128 && OVLU3E <= OVLUE, "ovl.asm: chunk U3"
        DISPLAY "FOVL OVLU with U3: ", /D, OVLU3E - OVLU, " of ", /D, OVLUE - OVLU, " bytes"
        IF FPST
        OVLCHUNK ZB2 + 0A00h, OVLU3E    ; chunk U4, the lower half of code 10's page
OVLU4S:
; PPPUSH (FPST; MAKE): the kept term of the next level, stale. Clobbers A, L.
PPPUSH:
        ld      a,(PPLV)
        inc     a
        ld      (PPLV),a
        cp      PPSN
        jr      c,.pu
        ld      a,PPSN - 1
.pu:    rrca
        rrca
        rrca
        ld      (PPSP),a
        ld      l,a
        ld      a,h
        ld      h,HIGH PPS
        ld      (hl),0
        ld      h,a
        ret
; PPPOP (FPST; UNMAKE): the parent's kept term again. A level from PPSN - 1 on finds its place used by others: stale.
; Clobbers A, HL.
PPPOP:  ld      a,(PPLV)
        dec     a
        jp      m,.b                    ; no such MAKE since the last reset (a game move taken back)
        ld      (PPLV),a
        cp      PPSN - 1
        jr      nc,.s
        rrca
        rrca
        rrca
        ld      (PPSP),a
        ret
.b:     xor     a
        ld      (PPLV),a
        ld      (PPSP),a
.s:     PPSTALE
        ret
OVLU4E:
        ENT
        ASSERT  OVLU4E - OVLU4S <= 128 && OVLU4E <= OVLUE, "ovl.asm: chunk U4"
        DISPLAY "FOVL OVLU with U4: ", /D, OVLU4E - OVLU, " of ", /D, OVLUE - OVLU, " bytes"
        ENDIF
        IF FOVS
        OVLCHUNK ZB2 + 0B00h, OVLU4E    ; chunk U5, the lower half of code 11's page
OVLU5S:
SIDEOK: SIDEOKB
OVLU5E:
        ENT
        ASSERT  OVLU5E - OVLU5S <= 128 && OVLU5E <= OVLUE, "ovl.asm: chunk U5"
        DISPLAY "FOVL OVLU with U5: ", /D, OVLU5E - OVLU, " of ", /D, OVLUE - OVLU, " bytes"
        ENDIF
        ENDIF
        ENDIF

;------------------------------------------------------------------------------
; OVLCP - INIT1, before VTINIT: PSTDAT and PST2 from the file (3D00h-3EFFh) to
; the move stack (PSTRD1, PSTRD3), where VTINIT reads them, and the chunks
; U0, U1 to OVLU. Runs in place, in the lower half of code 5's page, which
; VTINIT overwrites afterwards (it is called once, by INIT1).
;   Clobbers: BC, DE, HL.
;------------------------------------------------------------------------------
        ORG     OVFC
OVLCP:
        IF !FNOV && !N48
        ld      hl,PSTPG1
        ld      de,PSTRD1
        ld      bc,512
        ldir
        ENDIF
        IF !N48Z
        ld      hl,OVF                  ; U0
        ld      de,OVLU
        ld      bc,OVLU0E - OVLU0S
        ldir
        IF OVLU1E > OVLU1S
        ld      hl,OVFL                 ; U1, after U0 (DE)
        ld      bc,OVLU1E - OVLU1S
        ldir
        ENDIF
        IF FCKR && MACH != 2
        IF N48
        ld      hl,OVFL + 80h
        ELSE
        ld      hl,ZB2 + 700h
        ENDIF
        ld      bc,OVLU2E - OVLU2S
        ldir
        ENDIF
        IF FSEEF && MACH = 2
        ld      hl,ZB2 + 700h           ; U2
        ld      bc,OVLU2E - OVLU2S
        ldir
        IF FPKX && !FNOV
        ld      hl,ZB2 + 900h           ; U3
        ld      bc,OVLU3E - OVLU3S
        ldir
        IF FPST
        ld      hl,ZB2 + 0A00h          ; U4
        ld      bc,OVLU4E - OVLU4S
        ldir
        IF FOVS
        ld      hl,ZB2 + 0B00h          ; U5
        ld      bc,OVLU5E - OVLU5S
        ldir
        ENDIF
        ENDIF
        ENDIF
        ENDIF
        ENDIF
        IF N48 && N48M && !N48Z
        ld      hl,N48FAT               ; more of the network's code
        ld      de,N48F
        ld      bc,N48FE - N48F
        ldir
        IF N48Y
        IF FKBN
        ld      hl,N48F2AT              ; (DE = N48FE)
        ld      bc,N48F2E - N48FE
        ldir
        ld      hl,N48IAT
        ld      de,N48I
        ld      bc,N48IE - N48I
        ldir
        ENDIF
        ENDIF
        ENDIF
        IF FNQM
        ld      hl,N48B                 ; the network's cold code into the hidden rows of the screen
        ld      de,HIDA
        ld      bc,HIDAE - HIDA
        ldir
        ld      de,HIDB
        ld      bc,HIDBE - HIDB
        ldir
        ENDIF
        IF FRTF
        ld      hl,RTD                  ; FRTF: the value pages VTINIT is about to write hold the plain set
        ld      b,32
.rt:    ld      (hl),0
        inc     l
        djnz    .rt
        ENDIF
        IF FRTB
        xor     a                       ; FRTB: no root yet
        ld      (RTKEY),a
        ENDIF
        ret
OVLCPE:
        ASSERT  $ <= OVFC + 80h
        IF FNQM
HIDA    EQU     55C0h                   ; 64 bytes behind the beeper's frame work (FAST48), 34 behind the next record of the game
HIDB    EQU     57DEh
        ORG     N48B
        DISP    HIDA
        MODULE  NX
        X48HID
        ENDMODULE
HIDAE:  ENT
        ASSERT  HIDAE <= 5600h
        DISP    HIDB
        MODULE  NX
        X48HID2
        ENDMODULE
HIDBE:  ENT
        ASSERT  HIDBE <= 5800h && $ <= N48B + 80h
        DISPLAY "N48 hidden rows: ", /D, HIDAE - HIDA, " of 64, ", /D, HIDBE - HIDB, " of 34 bytes"
        ENDIF
