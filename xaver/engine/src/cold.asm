;==============================================================================
; cold.asm - code that runs only between moves, run from 4C00h (FCOLD)
;
; Purpose. The program window 0100h-2FFFh is full: the release build leaves
; 82 bytes, and the search options FTHR, FLMP, FQTT and FSEEO need about 550.
; Code that runs only between moves can leave the window for RAM the engine
; owns and does not otherwise use, 4C00h-4DFFh (the 16-bit game keys' place
; until 2026.2).
;
; How. The program file ends at 3CFFh and cannot grow, so the code travels
; inside it, as INIT1's does: in the upper halves (80h-FFh) of ZB2's pages
; for the piece codes 7, 9, 10 and 11, which are zeros in the file and become
; Zobrist key bytes when ZINIT runs. INIT1 copies the four 128-byte halves end
; to end to 4C00h-4DFFh (COLDCP) before it jumps to ZINIT. Each chunk is assembled with
; DISP at its run address, so its labels, CALLs and JRs are those of
; 4C00h-4CFFh; each holds whole routines (ASSERTed), so no instruction and no
; fall-through crosses a chunk. On the Z80 the routines run at the same speed
; from there.
;
; What. THINK's set-up (THKS: once per THINK), GENLEG (the legal moves at the
; root and for the game's move input), KPKSET (once per THINK), PERFT (the
; move generator's test) and ENG_PLAY (the program's move input).
;
; Rules this layout depends on:
;   - nothing here may run before INIT1 (ENG_INIT and the harness call INITT,
;     which runs INIT1 once per load, before anything else);
;   - nothing else writes 4C00h-4DFFh (vars.asm keeps the range marked);
;   - each chunk fits its 128 bytes (ASSERTed below).
; The search trees are the default layout's node for node.
;==============================================================================

COLDRT  EQU     RB + 0C00h + 100h * N48Z               ; the run address of chunk 0

        MACRO   COLDCHUNK n, page       ; chunk n travels in the upper half of ZB2's page 'page'
        IF N48Z
        ORG     COLDRT + (n << 7)
        ELSEIF N48
        ORG     N48B + (page << 7)
        ELSE
        ORG     ZB2 + (page << 8) + 80h
        ENDIF
        DISP    COLDRT + (n << 7)
        ENDM
        MACRO   COLDEND n
        ASSERT  $ <= COLDRT + ((n + 1) << 7), "cold chunk overflows its 128 bytes"
        ENT
        ENDM

        COLDCHUNK 0, 7
;------------------------------------------------------------------------------
; THKS - THINK's set-up (search.asm THKSETB)
;
;   Out:      NZ when THINK ends here (only one legal move: RKIND 2; none
;             (FNLM): RKIND 3 and RBEST 0, 0; or a book move, BOOK's NZ); Z
;             to search.
;------------------------------------------------------------------------------
THKS:   THKSETB
        IF FNLM
        jr      c,.k0                   ; the list ends before its second entry: it is empty
        ENDIF
        jr      nz,.k1
        ld      a,2                     ; only one move
.k2:    ld      (RKIND),a
        or      a                       ; (NZ)
        ret
        IF FNLM
.k0:    ld      hl,0
        ld      (RBEST),hl
        ld      a,3
        jr      .k2
        ENDIF
.k1:    jp      BOOK                    ; NZ: a book move
        COLDEND 0

        COLDCHUNK 1, 9
GENLEG: GENLEGB
        IF FKPK
KPKSET: KPKSETB
        ENDIF
        IF FNUM = 1
; NUMTAB + the count of men, 2 to 32: 7 + the sixteenths by which the value grows, + 10h x half the side to move
NUMTAB  EQU     COLDRT + 0DFh
        ASSERT  SZ1 + 7 < 16 && SZ2 + 7 < 16 && SZ3 + 7 < 16 && SZ4 + 7 < 16 && ((TM1 | TM2 | TM3 | TM4) & 0FFE1h) = 0
        ASSERT  $ <= NUMTAB + 1 && LOW NUMTAB + 32 < 100h
        DS      NUMTAB + 1 - $
XK = 1
        REPT    32
        IF XK <= BND1
        DB      SZ1 + 7 + TM1 / 2 * 16
        ELSEIF XK <= BND2
        DB      SZ2 + 7 + TM2 / 2 * 16
        ELSEIF XK <= BND3
        DB      SZ3 + 7 + TM3 / 2 * 16
        ELSE
        DB      SZ4 + 7 + TM4 / 2 * 16
        ENDIF
XK = XK + 1
        ENDR
        ENDIF
        COLDEND 1

        IF N48Z
        ORG     SNAPP + POSLEN          ; code of the network's in the third chunk, behind the first position's cells
        N48COLD
        IF FTUN && FKPR
        KDIST1
        KDIST2
        KDIST3
        NULLWB
        ENDIF
COLDTAB: ASSERT $ <= COLDRT + 180h               ; (behind it the program's words)
        DISPLAY "N48 third cold chunk: ", /D, $ - COLDRT - 100h, " of 128 bytes"
        ELSE
        COLDCHUNK 2, 10
PERFT:  PERFTB
        COLDEND 2
        ENDIF

        COLDCHUNK 3, 11
ENG_PLAY:
        ENGPLAYB
        IF FRTB && MACH = 0
;------------------------------------------------------------------------------
; RTDATA - ENG_DATA id 4, the table sets and the routine that fills the value pages from them (rtb.asm); api.asm describes
; the interface. In: A = the id - 1, B = 0 ask, 1 loaded. Asking changes nothing; RTSEG is set once the file is in place.
;------------------------------------------------------------------------------
RTDATA: cp      3
        scf
        ret     nz                      ; not a file of this engine
        ld      c,2
        call    SEGIX
        ret     c                       ; no segment left for it
        ld      hl,WIN
        dec     b
        ret     nz                      ; (NC from SEGIX)
        ld      (RTSEG),a
        ret
        ENDIF
        COLDEND 3
