;==============================================================================
; movegen.asm - move generation and attack tests
;
; Purpose. Pseudo-legal moves per piece-list slot for full-width nodes, the
; legal list for the root and the program, and the attack questions the
; search asks: is a square attacked, is the side to move in check (CHKQ), did
; the move just made leave its own king in check (ILLEG).
;
; Lineage. The generator walks MicroChess's piece list and direction tables
; (DIRS, KNOFF) in MicroChess's order, as CalcSim Chess Poly-88 does. The order is
; not a detail: PICK chooses among equal order scores by position in the list,
; so the order decides the node counts, and node identity with CalcSim Chess Poly-88
; (10 Dec 2026) and then with CalcSim Chess C64 needed it entry for entry. The
; quiescence uses its own generator with the same output (genc.asm).
;
; Move entries are 4 bytes, 4-byte aligned: from, to, flag, order score.
; Flag: bits 0-2 the promotion piece type, 20h double pawn step, 40h
; castling, 80h en passant.
;
; Register use: H = BRDH while a generator walks the board; B = the target
; square; C = the slot (GEN) or a step count; DE = the direction table.
;
; Speed history on the Z80 (depth-3 bench, T-states per node, 10 Dec 2026):
; the first core 15,127; ADDQ, a quiet-move store without the capture,
; e.p. and promotion tests, -3.9 %; the attack test's knight and king steps
; unrolled (AKT) and pawn captures alone in quiescence, -2.9 %; CHKQ in place
; of a full in-check test, -6.7 % (13,352 -> 12,451).
;==============================================================================

; AKT - is piece B on square C + step? Jumps to AKYES if so; H = BRDH.
; Unrolled per step (immediate offset, no table pointer, no loop test): 10 Dec
; 2026, part of a pass that cut the depth-3 bench by 2.9 %.
        DEFINE+ AKNEAR 0                ; 1: AKYES lies in reach of a JR (FJMP; from the second ray on)
; AKRAY step, mask (FRIN): the first piece from square C along step: B under the mask? Jumps to AKYES if so; H = BRDH.
        MACRO   AKRAY step, mask
        ld      l,c
1:      RSTEP   step
        ld      a,(hl)
        or      a
        jr      z,1B
        and     mask
        cp      b
        IF FTUN && MACH = 2 || AKNEAR
        jr      z,AKYES
        ELSE
        jp      z,AKYES
        ENDIF
        ENDM
        MACRO   ATBYA                   ; A = the attacker's colour, inside ATTKD
        IF FABT
        ld      a,d
        ELSE
        ld      a,(ATBY)
        ENDIF
        ENDM
        MACRO   AKT step
        ld      a,c
        add     a,step
        ld      l,a
        IF !F88
        and     88h
        jr      nz,1F
        ENDIF
        ld      a,(hl)
        cp      b
        jp      z,AKYES
1:
        ENDM
        MACRO   AKTL step
        HOPL    c, step
        IF !F88
        and     88h
        jr      nz,1F
        ENDIF
        ld      a,(hl)
        cp      b
        jp      z,AKYES
1:
        ENDM

;------------------------------------------------------------------------------
; GENLEG - the legal moves of the side to move, at MVSTK
;
; Generates everything (CAPONL 0), then tries each move with MAKE, ILLEG and
; UNMAKE and keeps the legal ones in place. Used at the root and for the
; program's move input, never inside the search.
;
;   In:       the position.
;   Out:      MVHI = MVPUT = the end of the list; INCHK set.
;   Clobbers: AF, BC, DE, HL, AF', BC', DE', HL'.
;   Cycles:   cold (once per THINK or input check).
;------------------------------------------------------------------------------
        MACRO   GENLEGB                 ; (GENLEG's body: assembled here, or with FCOLD in cold.asm)
        ld      hl,MVSTK
        ld      (MVPUT),hl
        call    CHKME
        ld      (INCHK),a
        call    NOKILL
        call    GEN
        ld      hl,MVSTK
        ld      (MVCUR),hl
        ld      (TMPW),hl               ; TMPW = where the next legal move goes
        ld      hl,(MVPUT)
        ld      (MVHI),hl
.gl1:   call    ATEND
        jr      z,.gl3
        call    MAKEC
        call    ILLEG
        push    af
        ld      hl,(MVCUR)
        call    UNMAKEC
        pop     af
        jr      nz,.gl2
        ld      hl,(MVCUR)              ; keep it: copy down
        ld      de,(TMPW)
        ldi
        ldi
        ldi
        ldi
        ld      (TMPW),de
.gl2:   call    NEXTMV
        jr      .gl1
.gl3:   ld      hl,(TMPW)
        ld      (MVHI),hl
        ld      (MVPUT),hl
        ret

; NOKILL - no killer moves at this node (from 0FFh matches no move). Clobbers HL.
        ENDM
        IF !FCOLD
GENLEG: GENLEGB
        ENDIF

NOKILL: ld      hl,0FFFFh
        ld      (KIL1),hl
        ld      (KIL2),hl
        ret

; NEXTMV - MVCUR to the next 4-byte entry. Clobbers F, DE, HL.
NEXTMV: ld      hl,(MVCUR)
        ld      de,4
        add     hl,de
        ld      (MVCUR),hl
        ret

; ATEND - Z if MVCUR = MVHI. Out: HL = MVCUR, DE = MVHI. Clobbers AF, DE, HL.
ATEND:  ld      de,(MVHI)
        ld      hl,(MVCUR)
        ld      a,l
        cp      e
        ret     nz
        ld      a,h
        cp      d
        ret

;------------------------------------------------------------------------------
; ATTKD / CHKME / ATTOPP - the full attack test
;
; ATTKD: is square A attacked by colour ATBY? Pawns, knights and the king by
; their steps (AKT, unrolled); sliders by walking the eight lines (RAYO,
; RAYD). CHKME: is the side to move in check? ATTOPP: is square A attacked by
; the side not to move? This is the exact, slow answer; the search uses CHKQ
; and ILLEG, which reach the same answer from the move just made and call this
; only for the moves they cannot judge.
;
;   In:       A = the square (ATTKD, ATTOPP), ATBY (ATTKD).
;   Out:      NZ and A = 1: attacked; Z and A = 0: not.
;   Clobbers: AF, BC, D, HL.
;   Cycles:   535 T-states per node on the Z80, 170 cycles on the R800.
;------------------------------------------------------------------------------
CHKME:  ld      a,(STM)
        add     a,a                     ; slot 0 or 16: the king, MicroChess's convention
        ld      l,a
        ld      h,PLISTH
        ld      c,(hl)                  ; own king's square
        ld      a,(STM)
        xor     8
        ld      (ATBY),a
        ld      a,c
        jr      ATTKD
; ATTOPP: is square A attacked by the side not to move? ATBY becomes the
; opponent of STM, then ATTKD.
; GCAST asks it for the king's square and the squares the king crosses (FIDE
; Laws of Chess, 3.8.2).
ATTOPP: ld      c,a
        ld      a,(STM)
        xor     8
        ld      (ATBY),a
        ld      a,c
ATTKD:  ld      c,a                     ; C = the square
        ld      h,BRDH
        IF FCEL
        ld      a,0
.atby:
        ELSE
        ld      a,(ATBY)
        ENDIF
        IF FABT
        ld      d,a                     ; D = the colour from here on
        ENDIF
        or      1                       ; the attacking pawn's code: colour + type 1
        ld      b,a                     ; B = attacking pawn
        and     8
        ld      a,c
        jr      z,.white
        add     a,0Fh                   ; black pawns attack downwards
        JOFT    .pawn
.white: sub     11h
.pawn:  ld      l,a
        IF !F88
        and     88h                     ; the 0x88 test: an off-board square has bit 3 or 7 set
        jr      nz,.p2
        ENDIF
        ld      a,(hl)
        cp      b
        jp      z,AKYES
        IF FRI2
.p2:    inc     l                       ; the other capture square: two files to the right
        inc     l
        ELSE
.p2:    ld      a,l
        add     a,2                     ; the other capture square: two files to the right
        ld      l,a
        ENDIF
        IF !F88
        and     88h
        jr      nz,.knight
        ENDIF
        ld      a,(hl)
        cp      b
        jp      z,AKYES
.knight:
        IF FATK
        ATBYA                ; (FATK) no knight of that colour (EPCN): no knight steps
        or      EPCNL + 2
        ld      l,a
        ld      h,EPCNH
        ld      a,(hl)
        ld      h,BRDH
        or      a
        jr      z,.king
        ENDIF
        ATBYA                ; knights: the eight steps, unrolled
        or      2
        ld      b,a
        AKT     21h
        AKTL    1Fh
        AKT     12h
        AKT     0Eh
        AKT     0F2h
        AKT     0EEh
        AKT     0E1h
        AKTL    0DFh
.king:
        IF FAKK
; (FAKK) The attacking king stands where its slot says (0 White's, 16 Black's; never taken): one look-up of the
; vector from the square to it in CHKQ's table ATK answers what the eight steps answered (a king step: bit 04h,
; PBITS). 101 T against 360 on the Z80.
        ATBYA
        add     a,a
        ld      l,a
        ld      h,PLISTH
        ld      a,(hl)                  ; the king's square
        sub     c
        add     a,77h
        ld      l,a
        ld      h,ATKH
        ld      a,(hl)
        IF FSEEF
        and     04h
        jp      nz,AKYES                ; (FSEEF: H = ATKH says that the king was found)
        ld      h,BRDH
        ELSE
        ld      h,BRDH
        and     04h
        jp      nz,AKYES
        ENDIF
        ELSE
        ATBYA                ; the king
        or      3
        ld      b,a
        AKT     01h
        AKT     0FFh
        AKT     10h
        AKT     0F0h
        AKT     11h
        AKT     0Fh
        AKT     0EFh
        AKT     0F1h
        ENDIF
        IF FATK
        ATBYA                ; (FATK) no rook or queen of that colour: no orthogonal rays
        or      EPCNL + 6
        ld      l,a
        ld      h,EPCNH
        ld      a,(hl)
        inc     l
        or      (hl)
        ld      h,BRDH
        jr      z,.diag
        ENDIF
        ATBYA                ; rooks and queens: code AND 0Eh = colour + 6
        or      6
        ld      b,a
        IF FRIN
        AKRAY   01h, 0Eh                ; AND 0Eh merges rook (6) and queen (7) of the colour
        DEFINE+ AKNEAR FJMP
        AKRAY   0FFh, 0Eh
        AKRAY   10h, 0Eh
        AKRAY   0F0h, 0Eh
        ELSE
        IF FRI1
        call    RAYOR
        ELSE
        ld      d,01h
        call    RAYO
        ENDIF
        ret     nz
        IF FRI1
        call    RAYOL
        ELSE
        ld      d,0FFh
        call    RAYO
        ENDIF
        ret     nz
        ld      d,10h
        call    RAYO
        ret     nz
        ld      d,0F0h
        call    RAYO
        ret     nz
        ENDIF
.diag:
        IF FATK
        ATBYA                ; (FATK) no bishop or queen of that colour: no diagonal rays
        or      EPCNL + 5
        ld      l,a
        ld      h,EPCNH
        ld      a,(hl)
        inc     l
        inc     l
        or      (hl)
        ld      h,BRDH
        ret     z                       ; (A = 0, Z: not attacked)
        ENDIF
        ATBYA                ; bishops and queens: code AND 0Dh = colour + 5
        or      5
        ld      b,a
        IF FRIN
        AKRAY   11h, 0Dh                ; AND 0Dh merges bishop (5) and queen (7) the same way
        AKRAY   0Fh, 0Dh
        AKRAY   0EFh, 0Dh
        AKRAY   0F1h, 0Dh
        xor     a
        ret
        ELSE
        ld      d,11h
        call    RAYD
        ret     nz
        ld      d,0Fh
        call    RAYD
        ret     nz
        ld      d,0EFh
        call    RAYD
        ret     nz
        ld      d,0F1h
        jr      RAYD
        ENDIF

; AKSTEP - is piece B on square C + one of the steps at DE (0-terminated)? Clobbers AF, DE, L.
; (Nothing calls it since the steps are unrolled; FOVS and FOVM leave it out.)
        IF !FOVS && !FOVM
AKSTEP: ld      a,(de)
        or      a
        ret     z
        inc     de
        add     a,c
        ld      l,a
        and     88h
        jr      nz,AKSTEP
        ld      a,(hl)
        cp      b
        jr      nz,AKSTEP
        ENDIF
AKYES:  ld      a,1
        or      a
        ret

; RAYO / RAYD - the first piece from square C along step D: an orthogonal
; (RAYO) or diagonal (RAYD) slider of the code in B? NZ yes, Z no. Clobbers
; AF, L. RAYO: 184 T per node on the Z80, 58 cycles on the R800.
        IF !FRIN
        IF FRI1
RAYOR:  ld      l,c                     ; (FRI1) to the right
.walk:  inc     l
        ld      a,(hl)
        or      a
        jr      z,.walk
        jr      RAYO.end
RAYOL:  ld      l,c                     ; to the left
.walk:  dec     l
        ld      a,(hl)
        or      a
        jr      z,.walk
        jr      RAYO.end
        ASSERT  F88
        ENDIF
RAYO:   ld      l,c
.walk:  ld      a,l
        add     a,d
        ld      l,a
        IF !F88
        and     88h
        jr      nz,.no
        ENDIF
        ld      a,(hl)
        or      a
        jr      z,.walk
.end:   and     0Eh                     ; AND 0Eh merges rook (6) and queen (7) of the colour,
        cp      b                       ; so one compare finds either on a rank or file
        jr      z,AKYES
.no:    xor     a
        ret
; RAYD: as RAYO along a diagonal step D, for a bishop or queen of the code in B.
RAYD:   ld      l,c
.walk:  ld      a,l
        add     a,d
        ld      l,a
        IF !F88
        and     88h
        jr      nz,.no
        ENDIF
        ld      a,(hl)
        or      a
        jr      z,.walk
        and     0Dh                     ; AND 0Dh merges bishop (5) and queen (7) the same way
        cp      b
        jr      z,AKYES
.no:    xor     a
        ret
        ENDIF

;------------------------------------------------------------------------------
; THRT - does the move just made threaten a winning capture? (for FTHR)
;
;   LMR rests on a late quiet move rarely changing a node's score, and the
;   moves that do (captures, promotions, checks) are exempt by rule. A quiet
;   move whose piece now attacks a more valuable piece, or an undefended
;   piece that is not a pawn, is a capture one ply later that wins material
;   by construction, so it belongs with the forcing moves: LMR leaves it
;   unreduced. Such quiet threats are the null-move threats of Donninger [1],
;   met here one ply earlier. The test: the piece now on MTO against each
;   piece of the side to move (PLIST slots 1-15 of that side; the king, slot
;   0, is never a victim: an attack on it is a check, exempt already). The
;   geometry first (ATK at MTO - victim + 77h and the mover's bit, as CHKQ; a
;   slider walks the line by DIRT), then the values (SEEVS: a pawn is never a
;   victim; a victim worth more than the mover is a threat; one worth no more
;   is a threat only when ATTKD finds no defender of its own colour). Exact
;   for the geometry, not for the defence (ATTKD counts a pinned defender and
;   misses one behind the attacker). Measured on the 37 go positions at depth
;   4: 97,694 nodes instead of 88,541 (fewer reductions) at about 5 % more
;   T-states a node.
;
;   In:       MTO, STM (the victims' side), BRD, PLIST.
;   Out:      A = 1, NZ: a threat; A = 0, Z: none.
;   Clobbers: BC, DE, HL, THRV; ATBY when ATTKD runs.
;
; [1] C. Donninger, "Null move and deep search", ICCA Journal 16/3 (1993),
;     137-143.
;------------------------------------------------------------------------------
        IF FTHR
        IF FTHS
; (FTHS) The slot walk with a pointer. A slot's test is the vector's look-up alone: 14 of 15 end there. A captured
; piece (0CCh) gives an index of the table too, so the hit's path asks for it; the walk runs downwards, for the
; answer does not depend on the order. Three slots a round.
THRT:   ld      a,(MTO)
        ld      l,a
        ld      h,BRDH
        IF FTHM
        cpl
        add     a,78h
        ld      c,a                     ; C = 77h - the mover's square: and the victim's, that is the index
        ld      a,(hl)
        xor     8
        ELSE
        add     a,78h
        ld      c,a                     ; C = the mover's square + 78h: less the victim's and 1, that is the index
        ld      a,(hl)
        ENDIF
        or      0F0h
        ld      l,a
        ld      h,ATKH
        ld      b,(hl)                  ; B = the mover's attack bit (CHKQ's)
        ld      a,(STM)
        add     a,a
        add     a,15
        ld      e,a
        ld      d,PLISTH                ; DE = the last slot of the side to move
.t0:    REPT    3
        ld      a,(de)
        IF !FTHM
        cpl
        ENDIF
        add     a,c
        ld      l,a
        ld      a,(hl)
        and     b
        call    nz,.hit
        dec     e
        ENDR
        ld      a,e
        and     0Fh
        JOFT    nz,.t0
        ret                             ; A = 0, Z: no threat
.hit:   ld      l,a                     ; the mover's kind reaches the square in slot E
        ld      a,(de)
        cp      80h
        ret     nc                      ; captured
        ld      (THRV),a
        ld      h,BRDH
        ld      a,l
        and     0Fh
        ld      a,(de)
        ld      l,a
        jr      nz,.at                  ; a pawn's, knight's or king's step: nothing between
        IF FTHM
        add     a,c                     ; a slider: walk from MTO by DIRT[victim - MTO + 77h]
        ELSE
        sub     c                       ; a slider: walk from MTO by DIRT[victim - MTO + 77h]
        add     a,77h + 78h
        ENDIF
        ld      l,a
        ld      h,DIRTH
        push    bc
        ld      b,(hl)                  ; B = the step
        IF FTHM
        ld      a,77h
        sub     c
        ELSE
        ld      a,c
        sub     78h
        ENDIF
        ld      l,a
        ld      h,BRDH
        ld      a,(de)
        ld      c,a                     ; C = the victim's square
.w:     ld      a,l
        add     a,b
        ld      l,a
        cp      c
        jr      z,.wd
        ld      a,(hl)
        or      a
        jr      z,.w
        pop     bc
        jr      .no                     ; blocked
.wd:    pop     bc
.at:    ld      a,(hl)                  ; the victim's exchange value
        and     7
        add     a,SEEVS & 0FFh
        ld      l,a
        ld      h,SEEVS >> 8
        ld      a,(hl)
        cp      2
        jr      c,.no                   ; a pawn: never a threat here
        push    bc
        push    de
        ld      d,a
        IF FTHM
        ld      a,77h
        sub     c
        ELSE
        ld      a,c
        sub     78h
        ENDIF
        ld      l,a
        ld      h,BRDH
        ld      a,(hl)                  ; the mover's
        and     7
        add     a,SEEVS & 0FFh
        ld      l,a
        ld      h,SEEVS >> 8
        ld      a,(hl)
        cp      d
        jr      c,.yes                  ; worth more than the mover
        ld      a,(STM)                 ; worth no more: a threat only when undefended
        ld      (ATBY),a
        ld      a,(THRV)
        call    ATTKD
        jr      z,.yes
        pop     de
        pop     bc
.no:    ld      h,ATKH
        ret
.yes:   pop     de
        pop     bc
        pop     hl                      ; (the way back into the walk)
        ld      a,1
        or      a
        ret
        ELSE
        IF FTHG
THRTW:                                  ; (FTHG: the slot walk serves the sliders)
        ELSE
THRT:
        ENDIF
        ld      a,(MTO)
        ld      e,a                     ; E = the mover's square
        ld      l,a
        ld      h,BRDH
        ld      a,(hl)                  ; the mover's code
        ld      b,a
        and     7
        add     a,SEEVS & 0FFh
        ld      l,a
        ld      h,SEEVS >> 8
        ld      c,(hl)                  ; C = the mover's exchange value
        ld      a,b
        or      0F0h
        ld      l,a
        ld      h,ATKH
        ld      b,(hl)                  ; B = the mover's attack bit (CHKQ's)
        ld      a,(STM)
        add     a,a
        ld      d,a                     ; D = the side to move's king slot (0 or 16)
.t0:    inc     d                       ; the next slot; slot 16 or 32 ends the side
        ld      a,d
        and     0Fh
        ret     z                       ; A = 0, Z: no threat
        ld      l,d
        ld      h,PLISTH
        ld      a,(hl)
        cp      80h
        jr      nc,.t0                  ; captured (0CCh)
        IF FTHV
        ld      l,a                     ; (FTHV) THRV only for a piece the mover's kind reaches
        ELSE
        ld      (THRV),a                ; the victim's square
        ld      l,a
        ENDIF
        ld      a,e
        sub     l
        add     a,77h
        ld      l,a
        ld      h,ATKH
        ld      a,(hl)
        and     b
        jr      z,.t0                   ; the mover's kind does not reach it
        IF FTHV
        ld      h,PLISTH
        ld      l,d
        ld      l,(hl)                  ; L = the victim's square again
        and     0Fh
        ld      a,l
        ld      (THRV),a
        ELSE
        and     0Fh
        ld      a,(THRV)
        ld      l,a
        ENDIF
        jr      nz,.at                  ; a pawn's, knight's or king's step: nothing between
        sub     e                       ; a slider: walk from MTO by DIRT[victim - MTO + 77h]
        add     a,77h
        ld      l,a
        ld      h,DIRTH
        push    bc
        ld      b,(hl)                  ; B = the step
        ld      a,(THRV)
        ld      c,a                     ; C = the victim's square
        ld      h,BRDH
        ld      l,e
.w:     ld      a,l
        add     a,b
        ld      l,a
        cp      c
        jr      z,.wd
        ld      a,(hl)
        or      a
        jr      z,.w
        pop     bc
        jr      .t0                     ; blocked
.wd:    pop     bc
.at:    ld      h,BRDH                  ; L = the victim's square
        ld      a,(hl)
        and     7
        add     a,SEEVS & 0FFh
        ld      l,a
        ld      h,SEEVS >> 8
        ld      a,(hl)                  ; the victim's exchange value
        cp      2
        jr      c,.t0                   ; a pawn: never a threat here
        cp      c
        jr      z,.df
        jr      nc,.yes                 ; worth more than the mover
.df:    push    bc                      ; worth no more: a threat only when undefended
        push    de
        ld      a,(STM)
        ld      (ATBY),a
        ld      a,(THRV)
        call    ATTKD
        pop     de
        pop     bc
        jr      nz,.t0                  ; defended
.yes:   ld      a,1
        or      a
        ret
        ENDIF
        ENDIF

        IF FLMP
;------------------------------------------------------------------------------
; QCKT - does a quiet move give a direct check? (for FLMP)
;
;   The test on the board before the move: castling and under-promotions
;   (flag AND 47h) never; the king never; otherwise the piece on 'from' would
;   attack the king on C from 'to' (ATK and the mover's bit, as CHKQ; a
;   slider walks DIRT's line from 'to'; the from-square can lie between only
;   when the slider checked already, so it blocks only a line that is blocked).
;   Discovered checks are not seen.
;
;   In:       HL = the move entry (from, to, flag); C = the king's square.
;   Out:      A = 1, NZ: a check; A = 0, Z: none.
;   Clobbers: B, DE, HL.
;------------------------------------------------------------------------------
QCKT:   ld      e,(hl)                  ; E = from
        inc     hl
        ld      d,(hl)                  ; D = to
        inc     hl
        ld      a,(hl)
        and     47h
        jr      nz,.no                  ; castling, under-promotions
        ld      h,BRDH
        ld      l,e
        ld      a,(hl)                  ; the mover's code
        ld      b,a
        and     7
        cp      3
        jr      z,.no                   ; the king: no direct check
        ld      a,b
        or      0F0h
        ld      l,a
        ld      h,ATKH
        ld      b,(hl)                  ; B = its bit
        ld      a,d
        sub     c
        add     a,77h
        ld      l,a
        ld      a,(hl)
        and     b
        jr      z,.no
        and     0Fh
        jr      nz,.yes                 ; a pawn's or a knight's step
        ld      a,c                     ; a slider: from 'to' towards the king
        sub     d
        add     a,77h
        ld      l,a
        ld      h,DIRTH
        ld      b,(hl)
        ld      h,BRDH
        ld      l,d
.w:     ld      a,l
        add     a,b
        ld      l,a
        cp      c
        jr      z,.yes
        ld      a,(hl)
        or      a
        jr      z,.w
.no:    xor     a
        ret
.yes:   ld      a,1
        or      a
        ret
        ENDIF

;------------------------------------------------------------------------------
; CHKQ - is the side to move in check? (the fast form of CHKME)
;
; The same answer as CHKME, computed from the move that led to this node (the
; cells of the parent's MAKE). With a flag (castling, e.p., double step,
; promotion) it asks CHKME. Otherwise a check is either the moved piece
; attacking the king from 'to', or a line from the king through 'from' that
; now reaches an enemy slider. ATK[(to - king) + 77h] rules most moves out
; with one look-up; sliders then walk the line to 'to', and the discovery
; walks one line from the king.
;
; Introduced on 10 Dec 2026: the depth-3 bench went from 13,352 to 12,451
; T-states per node (-6.7 %). It was verified, not only tested: with
; -DCHKVERIFY every CHKQ is followed by CHKME and any difference spoils the
; node count; the search gates stayed equal. (In the quiescence INCHK only
; selects ILLEG's method, so node identity alone would not have caught a
; wrong answer there.)
;
;   In:       MFROM, MTO, MFLAG, MPC (the parent's MAKE), the position.
;   Out:      as CHKME: A = 1 and NZ in check, A = 0 and Z not.
;   Clobbers: AF, BC, DE, HL.
;   Cycles:   360 T-states per node on the Z80, 131 cycles on the R800.
;------------------------------------------------------------------------------
        IFDEF CHKVERIFY
; The verify build (-DCHKVERIFY): CHKQ against CHKME on every call; a mismatch
; adds about 4,000,000 to NODES (3D09h in NODES+1), so every node-count test fails.
CHKQ:   call    CHKQ0
        push    af
        call    CHKME
        pop     bc
        cp      b
        ret     z
        ld      hl,(NODES+1)
        ld      de,3D09h
        add     hl,de
        ld      (NODES+1),hl
        ret
; CHKQ0 / CHKQ: is the side to move in check after the move just made? Only the
; moved piece and the lines through its from-square can give a new check, so
; CHKQ tests those instead of every attacker (CHKME); a special move (MFLAG)
; takes CHKME's full test.
CHKQ0:
        ELSE
; CHKQ: the fast check test (see CHKQ0); under CHKVERIFY the entry that compares
; it with CHKME.
CHKQ:
        ENDIF
        ld      a,(MFLAG)
        IF FCKD
        and     0C0h                    ; (FCKD) a double step or a promotion is judged here like any move: the piece
        ELSE                            ; now on 'to' (the promoted one), or a line through 'from' (a double step's
        or      a                       ; passed square was empty before and after); castling and e.p. ask CHKME
        ENDIF
        jp      nz,CHKME
        ld      a,(STM)
        add     a,a
        ld      l,a
        ld      h,PLISTH
        ld      c,(hl)                  ; C = the king of the side to move
        ld      de,(MFROM)              ; E = from, D = to
        ld      h,BRDH
        ld      l,d
        ld      a,(hl)                  ; the piece that moved
        or      0F0h
        ld      l,a
        ld      h,ATKH
        ld      b,(hl)                  ; B = its bit
        ld      a,d
        sub     c
        add     a,77h
        ld      l,a
        ld      a,(hl)
        and     b
        JOFT    z,.disc                 ; no attack from 'to' on any line
        IF FCKR
        ld      h,DIRTH                 ; (B for a slider, below)
        ld      b,(hl)
        ld      l,d                     ; (CKST's checker)
        ENDIF
        and     0Fh
        jp      nz,AKYES                ; pawn, knight, king: no line to block
        IF !FCKR
        ld      h,DIRTH                 ; a slider: the line from the king to
        ld      b,(hl)                  ; 'to' must be empty
        ENDIF
        ld      h,BRDH
        ld      l,c
.w1:    ld      a,l
        add     a,b
        ld      l,a
        cp      d
        jp      z,AKYES
        ld      a,(hl)
        or      a
        jr      z,.w1
.disc:  ld      a,e                     ; a line from the king through 'from'?
        sub     c
        add     a,77h
        ld      l,a
        IF FKPM
        ld      h,DIRTH
        ld      a,(hl)
        or      a
        ret     z                       ; no line (most moves)
        ld      b,a                     ; B = the step from the king
        ld      h,ATKH
        ld      d,(hl)                  ; D = 60h rank/file, 50h diagonal
        ELSE
        ld      h,ATKH
        ld      d,(hl)                  ; D = 60h rank/file, 50h diagonal, else 0
        ld      h,DIRTH
        ld      a,(hl)
        or      a
        ret     z
        ld      b,a                     ; B = the step from the king
        ENDIF
        ld      h,BRDH
        ld      l,c
.w2:    ld      a,l
        add     a,b
        ld      l,a
        IF !F88
        and     88h
        jr      nz,.no
        ENDIF
        ld      a,(hl)
        or      a
        jr      z,.w2
        ld      e,a                     ; the first piece: an enemy slider of the
        ld      a,(STM)                 ; line's kind?
        xor     8
.knd:   bit     5,d                     ; (ILLEG joins with FKPM)
        jr      z,.diag
        or      6
        ld      b,a
        ld      a,e
        and     0Eh
        JOFT    .cmp
.diag:  or      5
        ld      b,a
        ld      a,e
        and     0Dh
.cmp:   cp      b
        jp      z,AKYES
.no:    xor     a
        ret

;------------------------------------------------------------------------------
; ILLEG - after MAKE, NZ if the mover's own king is attacked
;
; When the mover was not in check, did not move the king and did not capture
; en passant, only the line from the king through the vacated square can have
; opened: one DIRT look-up and at most one walk along that line. This is
; CalcSim Chess Poly-88's shortcut; the other cases take the full test (ILFULL).
;
;   In:       right after MAKE or MAKEQ: IXL = the flag, IXH = the mover (read
;             there since 2026.2, not from MFLAG and MPC: every caller calls
;             ILLEG next to MAKE); the position after the move, MFROM, INCHK.
;   Out:      NZ: illegal (the move must be taken back); Z: legal.
;   Clobbers: AF, BC, DE, HL.
;------------------------------------------------------------------------------
        IF FKPM
ILLEG:
        IF FEVL
        ld      a,(INCHK)
        rra
        jp      c,ILKG                  ; was in check
        ENDIF
        ld      a,ixh
        and     7
        cp      3
        jp      z,ILKG
ILNK:   ld      a,(STM)                 ; after MAKE: the opponent
        ELSE
ILLEG:  ld      a,(STM)                 ; after MAKE: the opponent
        ENDIF
        IF !(FNXF && FKPM)
        ld      (ATBY),a
        ENDIF
        xor     8
        add     a,a
        ld      l,a
        ld      h,PLISTH
        ld      c,(hl)                  ; C = the mover's king
        ld      a,ixl
        or      a
        jp      m,ILFULL                ; en passant
        IF !FKPM
        ld      a,ixh
        and     7
        cp      3
        jr      z,ILFULL                ; king move
        ENDIF
        IF !FEVL
        ld      a,(INCHK)
        and     1
        jr      nz,ILFULL               ; was in check
        ENDIF
        IF FKPM
        ASSERT  F88
        ld      a,(MFROM)
        sub     c
        add     a,77h
        ld      l,a
        ld      h,DIRTH
        ld      a,(hl)
        or      a
        ret     z                       ; the vacated square is on no line
        ld      b,a
        ld      h,ATKH
        ld      d,(hl)                  ; D = the line's kind, as in CHKQ
        ld      h,BRDH
        ld      l,c
.walk:  ld      a,l
        add     a,b
        ld      l,a
        ld      a,(hl)
        or      a
        JRF      z,.walk
        ld      e,a                     ; the first piece on the line: a slider of its kind?
        IF FNXF
        ld      a,(STM)
        ELSE
        ld      a,(ATBY)
        ENDIF
        IF FTUN && MACH = 2
        jr      CHKQ.knd
        ELSE
        jp      CHKQ.knd
        ENDIF
        ELSE
        ld      a,(MFROM)
        sub     c
        add     a,77h
        ld      l,a
        ld      h,DIRTH
        ld      a,(hl)
        or      a
        ret     z                       ; the vacated square is on no line
        ld      d,a
        ld      h,BRDH
        ld      l,c
.walk:  ld      a,l
        add     a,d
        ld      l,a
        IF !F88
        and     88h
        jr      nz,.ok
        ENDIF
        ld      a,(hl)
        or      a
        jr      z,.walk
        ld      e,a                     ; the first piece on the line
        ld      a,d
        cp      1
        jr      z,.orth
        cp      0FFh
        jr      z,.orth
        cp      10h
        jr      z,.orth
        cp      0F0h
        jr      z,.orth
        ld      a,(ATBY)
        or      5
        ld      b,a
        ld      a,e
        and     0Dh
        jr      .cmp
.orth:  ld      a,(ATBY)
        or      6
        ld      b,a
        ld      a,e
        and     0Eh
.cmp:   cp      b
        jp      z,AKYES
.ok:    xor     a
        ret
        ENDIF
        IF FNXF && FKPM
ILFULL: ld      a,(STM)
        ld      (ATBY),a
        ld      a,c
        ELSE
ILFULL: ld      a,c
        ENDIF
        jp      ATTKD

;------------------------------------------------------------------------------
; GEN - the pseudo-legal moves of the side to move, stored from MVPUT
;
; Walks the side's 16 slots and dispatches on the piece type through GTAB.
; QSTG = 1 (FSTG) gives the quiet stage, dropping the moves the capture stage
; already produced. (Its captures-only mode, CAPONL = 1, is gone since 2026.2,
; GENC replaced it in the search in 2026.1, after which
; no caller set CAPONL before GEN or GENONE; the mode's code was dead, 108
; bytes.)
;
;   In:       STM, QSTG, KIL1/KIL2 (order scores), MVPUT.
;   Out:      the entries from MVPUT on; MVPUT = the new end.
;   Clobbers: AF, BC, DE, HL.
;------------------------------------------------------------------------------
GEN:    ld      a,(STM)
        add     a,a
        ld      c,a                     ; C = first slot of the side (0 or 16)
.slot:  ld      h,PLISTH
        ld      l,c
        ld      a,(hl)
        cp      0CCh
        jr      z,.next                 ; captured
        ld      (GFROM),a
        IF FGNQ
        ld      hl,KIL1                 ; a killer's piece? ADDQ: JR to the killer tests, else LD A,n
        ld      b,18h
        cp      (hl)
        jr      z,.kp
        ld      l,LOW KIL2
        cp      (hl)
        jr      z,.kp
        ld      b,3Eh
.kp:    ld      hl,ADDQ
        ld      (hl),b
        ENDIF
        ld      l,a
        ld      h,BRDH
        ld      a,(hl)
        ld      (GCODE),a
        IF FHIST
        HROW                            ; FHIST: HCUR = this piece's history row
        ENDIF
        push    bc
        and     7                       ; GTAB: one entry per type, in one page
        add     a,a                     ; (GTAB is not page-aligned: + its low byte)
        add     a,LOW GTAB
        ld      l,a
        ld      h,GTAB >> 8
        ld      a,(hl)
        inc     l
        ld      h,(hl)
        ld      l,a
        ld      de,.back                ; the handlers end in RET: a pushed return address turns
        push    de                      ; the computed JP (HL) into a call
        jp      (hl)
.back:  pop     bc
.next:  inc     c
        ld      a,c
        and     0Fh
        JRF      nz,.slot
GNONE:  ret                             ; (FTTOB) GTAB's handler for no piece: no moves

        IF FTT
;------------------------------------------------------------------------------
; GENONE (FTT) - the moves of the piece in slot C only, as GEN generates them
;
; The transposition table offers a move; the TT stage checks it by generating
; the moves of the piece on its from-square, exactly as GEN would, and takes it
; only if it is among them. A stored move is therefore never trusted blindly,
; which also makes a key collision harmless.
;
;   In:       C = the slot, MVPUT.  Out: the entries, MVPUT.
;   Clobbers: AF, BC, DE, HL (through the piece's generator).
;------------------------------------------------------------------------------
GENONE: ld      h,PLISTH
        ld      l,c
        ld      a,(hl)
        ld      (GFROM),a
        ld      l,a
        ld      h,BRDH
        ld      a,(hl)
        ld      (GCODE),a
        IF FHIST
        HROW                            ; FHIST: as GEN (the 6510's GENONE runs GEN's full loop)
        ENDIF
        and     7
        add     a,a
        add     a,LOW GTAB
        ld      l,a
        ld      h,GTAB >> 8
        ld      a,(hl)
        inc     l
        ld      h,(hl)
        ld      l,a
        jp      (hl)                    ; (the handler returns to the caller)
        ENDIF

        NOCROSS 21, 36                  ; the ray loop, SLIDE.dir .. SLIDE.lend, in one DRAM row (2026.2)
GBIS:   ld      de,DIRS+4               ; the diagonals are DIRS' second half
        ld      c,4
        jr      SLIDE
GROOK:  ld      de,DIRS
        ld      c,4
        jr      SLIDE
GQUEEN: ld      de,DIRS
        ld      c,8
SLIDE:  ld      h,BRDH
.dir:   ld      a,(GFROM)
        ld      b,a
.ray:   ld      a,(de)                  ; walk the ray: one add, the 0x88 test, the look-up
        add     a,b
        ld      b,a
        IF FGNQ
        ld      l,a
        ELSE
        and     88h
        jr      nz,.end
        ld      l,b
        ENDIF
        ld      a,(hl)
        or      a
        jr      nz,.hit
        call    ADDQ                    ; an empty square: a quiet move
        JRF      .ray
        IF FGNQ
        ASSERT  F88
.hit:   jp      m,.end                  ; (off the board)
        ld      l,a
        ELSE
.hit:   ld      l,a
        ENDIF
        ld      a,(GCODE)
        xor     l                       ; a piece of the other colour (bit 3 differs): a capture;
        and     8                       ; own pieces stop the ray without a move
        call    nz,ADD0
.end:   inc     de
        dec     c
        JRF      nz,.dir
.lend:  ret
        ASSERT  (SLIDE.dir >> 8) == ((SLIDE.lend - 1) >> 8), "SLIDE's ray loop crosses a DRAM row (NOCROSS)"

GKNI:   ld      de,KNOFF
        ld      c,8
        jr      STEP
GKING:  ld      de,DIRS
        ld      c,8
        call    STEP
        jr      GCAST
; STEP: the one-step pieces, knight and king: each of the C offsets at DE from
; GFROM. An empty target is a move (not when CAPONL asks for captures only), an
; enemy piece a capture (ADD0).
        IF FGNQ
STEP:
.st1:   ld      hl,GFROM
        ld      a,(de)
        add     a,(hl)
        ld      b,a
        ld      l,a
        ld      h,BRDH
        ld      a,(hl)
        or      a
        jr      z,.st2
        jp      m,.st3                  ; (off the board)
        ELSE
STEP:   ld      h,BRDH
.st1:   ld      a,(GFROM)
        ld      b,a
        ld      a,(de)
        add     a,b
        ld      b,a
        and     88h
        jr      nz,.st3
        ld      l,b
        ld      a,(hl)
        or      a
        jr      z,.st2
        ENDIF
        ld      l,a
        ld      a,(GCODE)
        xor     l
        and     8
        call    nz,ADD0
        jr      .st3
.st2:   call    ADDQ
.st3:   inc     de
        dec     c
        JRF      nz,.st1
        ret

; GCAST: castling: the right, empty squares, the rook at home, the king not in
; check and not crossing an attacked square (FIDE 3.8.2).
GCAST:  ld      a,(STM)
        or      a
        ld      a,(CASTL)
        ld      b,0
        jr      z,.side
        rrca                            ; Black's rights are bits 2-3 of CASTL
        rrca
        ld      b,70h                   ; the back rank's base square: a1 (00h) or a8 (70h)
.side:  and     3
        ret     z
        ld      (GCRT),a
        ld      a,b
        ld      (GCBS),a
        add     a,4
        call    ATTOPP                  ; in check: no castling
        ret     nz
        ld      a,(GCRT)
        rrca
        jr      nc,.long
        ld      a,(GCBS)                ; O-O: f, g empty, rook on h
        add     a,5
        ld      l,a
        ld      h,BRDH
        ld      a,(hl)
        inc     l
        or      (hl)
        jr      nz,.long
        inc     l
        ld      a,(STM)
        or      6
        cp      (hl)
        jr      nz,.long
        ld      a,(GCBS)
        add     a,5                     ; f1/f8 must not be attacked (the king crosses it); g1/g8
        call    ATTOPP
        jr      nz,.long                ; is tested after the move by ILLEG, like any king move
        ld      a,(GCBS)
        add     a,6
        ld      b,a
        ld      a,40h                   ; flag 40h: castling
        call    ADDMV
.long:  ld      a,(GCRT)
        and     2
        ret     z
        ld      a,(GCBS)                ; O-O-O: b, c, d empty, rook on a
        inc     a
        ld      l,a
        ld      h,BRDH
        ld      a,(hl)
        inc     l
        or      (hl)
        inc     l
        or      (hl)
        ret     nz
        ld      a,(GCBS)
        ld      l,a
        ld      a,(STM)
        or      6
        cp      (hl)
        ret     nz
        ld      a,(GCBS)
        add     a,3                     ; d1/d8 crossed: not attacked; c1/c8 is ILLEG's, b1/b8 may be
        call    ATTOPP
        ret     nz
        ld      a,(GCBS)
        add     a,2
        ld      b,a
        ld      a,40h
        jp      ADDMV

; GPAWN - pawn moves: captures (left, right), the push, the double step; promotions to Q, R, B, N
GPAWN:  ld      a,(STM)
        or      a
        ld      c,10h
        jr      z,.all
        ld      c,0F0h
.all:   ld      a,(GFROM)
        add     a,c
        dec     a                       ; the two capture squares: forward and one file aside
        call    GPCAP
        ld      a,(GFROM)
        add     a,c
        inc     a
        call    GPCAP
        ld      a,(GFROM)
        add     a,c
        ld      b,a
        ld      h,BRDH
        ld      l,a
        ld      a,(hl)
        or      a
        ret     nz
        call    PROMRK                  ; a push onto the last rank: the promotions
        jr      z,GPPRO
        call    ADDQ
        ld      a,(STM)
        or      a
        ld      e,10h                   ; the start rank: rank 2 (10h) or rank 7 (60h)
        jr      z,.home
        ld      e,60h
.home:  ld      a,(GFROM)
        and     0F0h
        cp      e
        ret     nz
        ld      a,b
        add     a,c
        ld      b,a
        ld      l,a
        ld      a,(hl)
        or      a
        ret     nz
        ld      a,20h                   ; flag 20h: a double step (MAKE sets the e.p. square)
        jp      ADDMV
; GPCAP: a pawn's diagonal step to square A: an enemy piece there is a capture,
; on the last rank with the promotions; the en passant square gives the en
; passant capture (flag 80h); else nothing.
GPCAP:  ld      b,a
        and     88h
        ret     nz
        ld      h,BRDH
        ld      l,b
        ld      a,(hl)
        or      a
        jr      z,.ep                   ; an empty diagonal square: only an e.p. capture
        ld      l,a
        ld      a,(GCODE)
        xor     l
        and     8                       ; own piece: no capture
        ret     z
        call    PROMRK
        jr      z,GPPRO
        JFIT    ADD0
.ep:    ld      a,(EPSQ)
        cp      b
        ret     nz
        ld      a,80h                   ; flag 80h: en passant
        JFIT    ADDMV
GPPRO:  ld      a,7                     ; queen first: a promotion's best guess searched first
        call    ADDMV
        ld      a,6
        call    ADDMV
        ld      a,5
        call    ADDMV
        ld      a,2
        JFIT    ADDMV
; PROMRK - Z if square B is on the side's promotion rank. Clobbers AF.
PROMRK: ld      a,(STM)
        or      a
        ld      a,b
        jr      nz,.black
        and     0F0h                    ; rank 8 (70h) for White
        cp      70h
        ret
.black: and     0F0h                    ; rank 1 (00h) for Black: Z when the rank bits are 0
        ret

;------------------------------------------------------------------------------
; ADDQ - store the quiet move GFROM -> B
;
; Flag 0, an empty target, no promotion: ADDMV's result without its victim,
; e.p. and promotion tests. Order score: killer 38h / 37h, else the history
; counter HIST[piece][to] (FHIST), else 0. Introduced on 10 Dec 2026 for
; slider, knight and king moves to empty squares and single pawn pushes.
;
;   In:       GFROM, B = to, KIL1/KIL2, HCUR, MVPUT.
;   Out:      the entry at MVPUT, MVPUT + 4; H = BRDH.
;   Keeps:    B, C, DE.  Clobbers: AF, HL.
;   Cycles:   398 T-states per node on the Z80, 166 cycles on the R800.
;------------------------------------------------------------------------------
        IF FGNQ
        ASSERT  FHIST && (KIL1 >> 8) == (KIL2 >> 8)
ADDQ:   jr      .kil                    ; (GEN: 18h, or 3Eh for a piece on no killer's square)
        IF FCEL
.hist:  ld      hl,0
.hcur:
        ELSE
.hist:  ld      hl,(HCUR)               ; FHIST: not a killer: the history byte
        ENDIF
        ld      a,l                     ; HIST[piece][to] (0-36h)
        or      b
        ld      l,a
        ld      a,(hl)
.store: ld      hl,(MVPUT)
        ex      af,af'
        IF FCEL
        ld      a,0
.gfrom:
        ELSE
        ld      a,(GFROM)
        ENDIF
        ld      (hl),a
        inc     l
        ld      (hl),b
        inc     l
        ld      (hl),0
        inc     l
        ex      af,af'
        ld      (hl),a
        inc     hl
        ld      (MVPUT),hl
        ld      h,BRDH
        ret
.kil:   ld      a,(GFROM)
        ld      hl,KIL1                 ; killer 1 matches from and to: order score 38h
        cp      (hl)
        jr      nz,.k2
        inc     l
        ld      a,b
        cp      (hl)
        ld      a,38h
        jr      z,.store
        ld      a,(GFROM)
.k2:    ld      l,LOW KIL2
        cp      (hl)
        jr      nz,.hist
        inc     l
        ld      a,b
        cp      (hl)
        jr      nz,.hist
        ld      a,37h
        jr      .store
        ELSE
ADDQ:   ld      hl,(MVPUT)
        ld      a,(GFROM)
        ld      (hl),a
        inc     hl
        ld      (hl),b
        inc     hl
        ld      (hl),0
        inc     hl
        push    hl
        ld      hl,KIL1                 ; killer 1 matches from and to: order score 38h
        cp      (hl)
        jr      nz,.k2
        inc     hl
        ld      a,b
        cp      (hl)
        ld      a,38h
        jr      z,.store
        ld      a,(GFROM)
.k2:    ld      hl,KIL2
        cp      (hl)
        IF FHIST
        jr      nz,.hist
        inc     hl
        ld      a,b
        cp      (hl)
        ld      a,37h
        jr      z,.store
.hist:  ld      hl,(HCUR)               ; FHIST: not a killer: the history byte
        ld      a,l                     ; HIST[piece][to] (0-36h)
        or      b
        ld      l,a
        ld      a,(hl)
        ELSE
        ld      a,0
        jr      nz,.store
        inc     hl
        ld      a,b
        cp      (hl)
        ld      a,0
        jr      nz,.store
        ld      a,37h
        ENDIF
.store: pop     hl
        ld      (hl),a
        inc     hl
        ld      (MVPUT),hl
        ld      h,BRDH
        ret
        ENDIF

;------------------------------------------------------------------------------
; ADDMV - store GFROM -> B with flag A and its order score
;
; Order scores: captures 40h + 8 x victim - attacker (MVV-LVA on the type
; codes [1]), killers 38h / 37h, queening + 60h, under-promotions 1, quiet
; moves the history counter (FHIST) or 0. These are CalcSim Chess Poly-88's numbers
; with CalcSim Chess C64's history added; PICK takes the highest, the first of equals.
;
;   In:       GFROM, B = to, A = flag, CAPONL, QSTG, MVPUT.
;   Out:      the entry at MVPUT, MVPUT + 4 (or nothing, when QSTG drops it);
;             H = BRDH.
;   Keeps:    B, C, DE.  Clobbers: AF, HL.
;
; [1] Chess Programming Wiki, "MVV-LVA", https://www.chessprogramming.org/MVV-LVA
;------------------------------------------------------------------------------
ADD0:   xor     a
; ADDMV: the entry with the flag in A (ADD0 above: flag 0, a plain move).
ADDMV:
        IF FSTG
        push    af                      ; FSTG's quiet stage (QSTG): drop the capture
        ld      a,(QSTG)                ; stage's moves: captures, e.p. and queen
        or      a                       ; promotions; keep under-promotions (with
        jr      z,.go                   ; or without a capture), castling, double steps
        ld      h,BRDH
        pop     af
        push    af
        cp      7
        jr      z,.drop
        or      a
        jp      m,.drop
        and     7
        jr      nz,.go
        ld      l,b
        ld      a,(hl)
        or      a
        jr      z,.go
.drop:  pop     af
        ret                             ; (H = BRDH, as ADDMV returns)
.go:    pop     af
        ENDIF
        push    de
        ld      d,a                     ; D = flag
        ld      hl,(MVPUT)
        ld      a,(GFROM)
        ld      (hl),a
        inc     hl
        ld      (hl),b
        inc     hl
        ld      (hl),d
        inc     hl
        push    hl
        ld      l,b
        ld      h,BRDH
        ld      a,(hl)
        and     7
        ld      e,a                     ; E = victim type
        bit     7,d
        jr      z,.am1
        ld      e,1                     ; en passant: a pawn
.am1:   ld      a,e
        or      a
        jr      z,.quiet
        add     a,a
        add     a,a                     ; MVV-LVA: 40h + 8 x victim - attacker type, so every
        add     a,a                     ; capture outranks the killers and quiet moves
        add     a,40h
        ld      e,a
        ld      a,(GCODE)
        and     7
        ld      l,a
        ld      a,e
        sub     l
        jr      .prom
.quiet: ld      a,(GFROM)
        ld      l,a
        ld      a,(KIL1)
        cp      l
        jr      nz,.k2
        ld      a,(KIL1+1)
        cp      b
        ld      a,38h
        jr      z,.prom
.k2:    ld      a,(KIL2)
        cp      l
        IF FHIST
        jr      nz,.hist
        ld      a,(KIL2+1)
        cp      b
        ld      a,37h
        jr      z,.prom
.hist:  ld      hl,(HCUR)               ; FHIST: the history byte of the piece GEN
        ld      a,l                     ; works on (castling: the king; a double
        or      b                       ; step or a promotion: the pawn)
        ld      l,a
        ld      a,(hl)
        ELSE
        ld      a,0
        jr      nz,.prom
        ld      a,(KIL2+1)
        cp      b
        ld      a,0
        jr      nz,.prom
        ld      a,37h
        ENDIF
.prom:  ld      e,a
        ld      a,d
        and     7
        jr      z,.store
        cp      7
        jr      z,.queen
        ld      e,1                     ; under-promotion
        jr      .store
.queen: ld      a,e
        add     a,60h
        ld      e,a
.store: pop     hl
        ld      (hl),e
        inc     hl
        ld      (MVPUT),hl
        pop     de
        ld      h,BRDH
        ret
