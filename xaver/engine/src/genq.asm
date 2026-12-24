;==============================================================================
; CalcSim Chess MSX, engine Xaver: GENQ, the quiet stage's generator (2026.2: go depth 4
; 2.4 % less time a node on the Z80, 3.3 % on the R800, the same trees; adopted)
;
; Purpose. At a full-width node the staged search (FSTG, CalcSim Chess C64's: +13.8 Elo [+3.1, +24.5] in
; 2,090 games; adopted) tries
; the table move, then the captures (GENC), and only then, if owed, the quiet
; moves. Until GENQ the quiet stage ran the full generator GEN with QSTG = 1,
; ADDMV throwing the capture stage's moves away again. GENQ stores the same
; entries in the same order (the identity gates compare node counts, and PICK
; swaps entries, so the order of the whole list counts) at about a third of
; the cost per move:
;   - per piece: the slots of the side in order, the directions in DIRS /
;     KNOFF order (GEN's), per pawn the push and the double step;
;   - per move: from, to, flag (0, or 20h for a double step), and the order
;     score ADDQ / ADDMV give a quiet move: 38h for killer 1, 37h for killer 2,
;     else the history byte HIST[piece][to] (FHIST);
;   - kept from GEN: castling (GCAST, after the king's steps) and a pawn on its
;     7th rank (GPAWN: its under-promotions survive the quiet stage, scored 1),
;     both through GQGEN with GEN's cells set as GEN sets them.
;
; Lineage. GENC (2026.1: with it a node cost 10,363 Z80 T instead of 12,451) showed the method on the captures: the move
; pointer in DE for the whole list, the off-board sentinel 80h in BRD (CLRPOS)
; so that a ray step is add, load, test. A trial without ADDQ's PUSH/POP (no gain
; beyond the noise, rejected) showed why the old quiet path
; could not be tuned in place: per quiet move one CALL ADDQ with five cell
; reads (MVPUT, GFROM, KIL1, KIL2, HCUR) and the write of MVPUT, 268 Z80 T
; (295 with the MSX's M1 wait) on top of the ray step. In GENQ a quiet move
; costs QSTO's 17 instructions, 85 T (102 with M1 waits), 22 R800 cycles
; before the data waits of its four stores and one load.
;
; Why it fits the Z80 and the R800. Every per-move value is in a register:
; B = from, L = to, DE = the entry, and the history row in the alternate set
; (C' its low-byte bits 00h/08h/80h/88h, H' its page; the rows live in the
; off-board halves of 0x88 pages, so to OR bits is the byte's address). One
; EXX pair reaches it: 8 T, 2 R800 cycles, no memory access; the R800 pays 4
; cycles and a data wait for each cell access it replaces. The killers are
; tested once per piece, not per move: a piece whose square is neither
; killer's 'from' cannot store a killer move. For the (about one or two per
; node) pieces that can, KFIX rescans the piece's few entries afterwards.
;
; Measured (m.sh, go d4 37 positions 88,541 nodes; mates d4 30 positions
; 66,962 nodes; all node-identical):
;   go d4    Z80 15,134 -> 14,765 T/n (-2.4 %), R800 5,368 -> 5,189 c/n (-3.3 %)
;   mates d4 Z80 14,864 -> 14,479 T/n (-2.6 %), R800 5,277 -> 5,093 c/n (-3.5 %)
; Of it, KFIX (instead of GEN's handler for a killer's piece) -0.2 % go d4,
; -0.4 / -0.6 % mates d4. GENQ's routines: ~160 R800 c/n, ~480 Z80 T/n (go
; d4 profile). GEN still serves GENONE (the TT stage), the FQSC evasion nodes,
; the root and the API: ~145 R800 c/n with ADDQ, ADDMV, SLIDE and STEP.
;==============================================================================

; QSTO flag: store the quiet move B -> L (an empty square) with the given flag
; and its history score HIST[row][L], the row held in the alternate set (C' =
; its bits, H' = its page). DE = the entry; INC E inside the 4-byte entry
; (MVSTK and every entry are 4-aligned), INC DE after it.
; Keeps B, C, H, L; uses A, the alternate L'. 17 instructions: 85 Z80 T (102
; with M1 waits), 22 R800 cycles before data waits (4 stores, 1 load).
        MACRO   QSTO flag
        ld      a,b
        ld      (de),a
        inc     e
        ld      a,l
        ld      (de),a
        inc     e
        IF flag == 0
        xor     a
        ELSE
        ld      a,flag
        ENDIF
        ld      (de),a
        inc     e
        ld      a,l
        exx
        or      c
        ld      l,a
        ld      a,(hl)
        exx
        ld      (de),a
        inc     de
        ENDM

;------------------------------------------------------------------------------
; GENQ: the quiet moves of the side to move from MVPUT, as GEN with QSTG = 1.
; In:       MVPUT, STM, PLIST, BRD, KIL1/KIL2, HIST; QSTG = 1 (GEN's handlers
;           run for castling and for a pawn on its 7th rank).
; Out:      MVPUT = the end of the list; HCUR = the history row of the side's
;           last live slot (GEN leaves it there; PQSC reads it later).
; Clobbers: A, BC, DE, HL, IX, the alternate BC', DE', HL', flags; GFROM,
;           GCODE (only when GEN's handlers run).
; Cycles:   go d4 profile: about 480 Z80 T and 160 R800 c per node in all.
;------------------------------------------------------------------------------
GENQ:   ld      de,(MVPUT)
        ld      a,(STM)
        add     a,a
        ld      ixl,a                   ; IXL = the side's first slot (0, 16)
GQSLOT: ld      a,ixl
        ld      l,a
        ld      h,PLISTH
        ld      a,(hl)
        IF FGNQ
        or      a
        call    p,GQPIECE               ; (captured: 0CCh)
        ELSE
        cp      0CCh
        call    nz,GQPIECE              ; (captured: 0CCh)
        ENDIF
        inc     ixl
        ld      a,ixl
        and     0Fh
        jr      nz,GQSLOT
        ld      (MVPUT),de
        exx                             ; HCUR = the last piece's row
        ld      l,c
        ld      (HCUR),hl
        exx
        ret

;------------------------------------------------------------------------------
; GQPIECE: the quiet moves of one piece. Loads its history row into C'/H',
; picks its handler from GQT, and runs it; a piece on a killer's 'from'
; square runs it through GQKIL, which fixes the killer scores afterwards.
; In:       A = from; DE = the next entry; H' free. Out: DE advanced.
; Clobbers: A, BC, HL, IXH, alternate set, flags (keeps IXL).
;------------------------------------------------------------------------------
GQPIECE:
        ld      b,a                     ; B = from
        ld      l,a
        ld      h,BRDH
        ld      a,(hl)
        add     a,a
        ld      c,a                     ; C = 2 x code (bit 4 = the colour)
        add     a,LOW HCT
        exx
        ld      l,a
        ld      h,HIGH HCT
        ld      c,(hl)                  ; C' = the history row's bits
        inc     l
        ld      h,(hl)                  ; H' = its page
        exx
        ld      a,c                     ; HL = the handler: GQT[2 x type]
        and     0Eh
        add     a,LOW GQT
        ld      l,a
        ld      h,HIGH GQT
        ld      a,(hl)
        inc     l
        ld      h,(hl)
        ld      l,a
        ld      a,(KIL1)                ; can this piece store a killer move?
        cp      b
        jr      z,GQKIL
        ld      a,(KIL2)
        cp      b
        jr      z,GQKIL
GQJP:   jp      (hl)                    ; (the handler returns to GQSLOT)
GQKIL:  push    de                      ; a killer's piece: its first entry
        call    GQJP
        pop     hl
;------------------------------------------------------------------------------
; KFIX: give the piece's entries HL..DE the killer scores ADDQ / ADDMV give:
; killer 2 (37h) first, then killer 1 (38h), so that killer 1 wins when both
; name the same move, as in ADDQ's order of tests. An entry matches by 'to'
; alone (every entry here is B's), and only with flag AND 7 = 0: an under-
; promotion keeps its score 1 even when it is a killer (ADDMV). One entry at
; most matches each killer (a piece's quiet 'to' squares differ), so the scan
; stops at it. Castling entries (ADDMV) already carry the same score.
; In:       HL = the piece's first entry, DE = the end, B = from.
; Clobbers: A, C, IXH, flags (keeps HL, DE, B).
;------------------------------------------------------------------------------
KFIX:   ld      a,(KIL2)
        cp      b
        jr      nz,.k1
        ld      a,(KIL2+1)
        ld      c,37h
        call    .scan
.k1:    ld      a,(KIL1)
        cp      b
        ret     nz
        ld      a,(KIL1+1)
        ld      c,38h
.scan:  push    hl
        ld      ixh,a                   ; IXH = the killer's 'to'
.s:     ld      a,l
        cp      e
        jr      nz,.t
        ld      a,h
        cp      d
        jr      z,.e
.t:     inc     l
        ld      a,(hl)
        inc     l
        cp      ixh
        jr      nz,.n
        ld      a,(hl)
        and     7
        jr      nz,.n
        inc     l
        ld      (hl),c
        jr      .e
.n:     inc     l
        inc     hl
        jr      .s
.e:     pop     hl
        ret

;------------------------------------------------------------------------------
; GQPRO: a pawn on its 7th rank: GEN's GPAWN (QSTG = 1 keeps the under-
; promotions, also those that capture). GQGEN: run GEN's routine HL for the
; piece on B with GEN's cells as GEN sets them (MVPUT, GFROM, GCODE, HCUR).
; In:       HL = the routine, B = from, C = 2 x code, DE = the next entry.
; Out:      DE = MVPUT after it. Keeps BC (KFIX needs B).
;------------------------------------------------------------------------------
GQPRO:  ld      hl,GPAWN
GQGEN:  ld      (MVPUT),de
        ld      a,b
        ld      (GFROM),a
        ld      a,c
        rrca
        ld      (GCODE),a
        exx
        ld      l,c
        ld      (HCUR),hl
        exx
        push    bc
        call    GQJP
        pop     bc
        ld      de,(MVPUT)
        ret

;------------------------------------------------------------------------------
; The handlers. In: B = from, C = 2 x code, DE = the next entry, the history
; row in C'/H'. Out: DE advanced. Each returns with RET.
; GQSTEP: one step along each offset of the 0-terminated list at DE' (knight:
; KNOFF; king: DIRS); an empty square is a quiet move (the sentinel 80h and
; any piece end it). Per offset 12 instructions without a store.
;------------------------------------------------------------------------------
GQKNI:  exx
        ld      de,KNOFF
        exx
; GQSTEP: the quiet steps of a knight or king (the list at DE', see the
; handlers' note above).
GQSTEP: ld      h,BRDH
.st:    exx
        ld      a,(de)
        inc     de
        exx
        or      a
        ret     z
        add     a,b
        ld      l,a
        ld      a,(hl)
        or      a
        jr      nz,.st
        QSTO    0
        jr      .st

; the king: its eight steps, then castling by GCAST (GEN's order)
GQKING: exx
        ld      de,DIRS
        exx
        call    GQSTEP
        ld      hl,GCAST
        jp      GQGEN

; GQRAYS: the sliders: along each direction of the 0-terminated list at DE'
; (bishop DIRS + 4, rook ROOKD, queen DIRS: GEN's order), every empty square
; up to the first piece or the sentinel. Per square 6 instructions + QSTO.
GQBIS:  exx
        ld      de,DIRS+4
        jr      GQRAYS
GQROOK: exx
        ld      de,ROOKD
        jr      GQRAYS
GQQUEEN:
        exx
        ld      de,DIRS
GQRAYS: exx
        ld      h,BRDH
.d:     exx
        ld      a,(de)
        inc     de
        exx
        or      a
        ret     z
        ld      c,a
        ld      l,b
.r:     ld      a,l
        add     a,c
        ld      l,a
        ld      a,(hl)
        or      a
        jr      nz,.d
        QSTO    0
        jr      .r

; GQPAWN: the push and, from the home rank, the double step (flag 20h); its
; captures are the capture stage's. On its 7th rank: GQPRO. IXH = 0 marks the
; home rank across the first QSTO.
GQPAWN: ld      h,BRDH
        ld      a,b
        and     0F0h
        bit     4,c                     ; black?
        jr      nz,.blk
        cp      60h                     ; white: 7th rank 60h, home 10h, step 10h
        jp      z,GQPRO
        sub     10h
        ld      c,10h
        jr      .go
.blk:   cp      10h                     ; black: 7th rank 10h, home 60h, step F0h
        jp      z,GQPRO
        sub     60h
        ld      c,0F0h
.go:    ld      ixh,a                   ; IXH = 0 on the home rank
        ld      a,b
        add     a,c
        ld      l,a
        ld      a,(hl)
        or      a
        ret     nz
        QSTO    0
        ld      a,ixh
        or      a
        ret     nz
        ld      a,l
        add     a,c
        ld      l,a
        ld      a,(hl)
        or      a
        ret     nz
        QSTO    20h
        ret
