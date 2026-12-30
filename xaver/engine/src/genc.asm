;==============================================================================
; genc.asm - the quiescence's move generator
;
; Purpose. GENC stores exactly the moves GEN stored with CAPONL = 1 (a mode of
; GEN that 2026.2 removed as dead code), entry for entry and
; in the same order: the side's slots in order; per piece the directions in
; DIRS / KNOFF order; per pawn the left capture, the right capture, then (on its
; 7th rank) the queening push. PICK swaps entries, so the order of the whole
; list, not only of equal scores, fixes the node counts; a victim-first
; generator, faster on paper, was rejected for that reason.
;
; Why it exists. In CalcSim Chess Poly-88's search 89 % of the nodes are quiescence
; nodes, and they generate captures only; the first speed pass on the quiet
; moves (10 Dec 2026) gained 3.9 % and showed that the quiescence generator
; was the real cost. GENC (written the same evening) took the depth-3 bench
; from 12,451 to 10,363 T-states per node (-16.8 %), with three Z80 tricks:
;   - the off-board bytes of BRD hold the sentinel 80h (CLRPOS), so a ray
;     step is add, load, test, with no separate edge test;
;   - each piece type has its own unrolled code with the steps and the
;     MVV-LVA base as immediate operands;
;   - the move pointer stays in DE and the slot in IXL for the whole list;
;     a page-aligned handler table is indexed by 2 x type + 2 x STM.
; The first build indexed the handler table without its low byte while the
; table was only 32-byte aligned: the search hung at depth 2. GCT has been
; page aligned since.
;
; Registers: H = BRDH, L = the square probed, B = from, C = the enemy's colour
; (0 or 8), DE = the next free entry (4-byte entries; INC E inside an entry),
; IXL = the slot. IXL is the undocumented low half of IX; the Z80 and the R800
; both execute it.
; Capture test: the byte on L is an enemy piece iff it is non-zero and
; (byte AND 88h) = C: own pieces and the sentinel fail it for either colour.
; Order score (ADDMV's): 40h + 8 x victim type - attacker type; a queening
; + 60h; en passant 47h.
;==============================================================================

; GCEND: a handler's end: back to the slot loop (FGCU: RET to the unrolled slot's CALL)
        MACRO   GCEND
        IF FGCU
        ret
        ELSE
        jp      GCNEXT
        ENDIF
        ENDM

; STC base: store B -> L, flag 0, score 8 x (type of the piece on L) + base
        MACRO   STC base
        ld      a,b
        ld      (de),a
        inc     e
        ld      a,l
        ld      (de),a
        inc     e
        xor     a
        ld      (de),a
        inc     e
        ld      a,(hl)
        and     7
        add     a,a
        add     a,a
        add     a,a
        add     a,base
        ld      (de),a
        inc     de
        ENDM

; CRAY step, base: the first piece from B along step; a capture if an enemy
        MACRO   CRAY step, base
        ld      l,b
1:      ld      a,l
        add     a,step                  ; the step is an immediate operand: no direction table
        ld      l,a
        ld      a,(hl)                  ; the sentinel 80h on off-board squares ends the ray here
        or      a                       ; too: no separate 0x88 test (it is non-zero)
        jr      z,1B
        and     88h                     ; enemy piece: (byte AND 88h) = C; own pieces and the
        cp      c                       ; sentinel fail for either colour
        jr      nz,2F
        STC     base
2:
        ENDM

; CSTEP step, base: the square B + step; a capture if an enemy stands there
        MACRO   CSTEP step, base
        ld      a,b
        add     a,step
        ld      l,a
        ld      a,(hl)
        or      a
        jr      z,1F
        and     88h
        cp      c
        jr      nz,1F
        STC     base
1:
        ENDM

; PCAP step: a pawn capture to B + step (not onto the last rank), or en passant
        MACRO   PCAP step
        ld      a,b
        add     a,step
        ld      l,a
        ld      a,(hl)
        or      a
        jr      z,3F
        and     88h
        cp      c
        jr      nz,4F
        STC     3Fh
        jr      4F
3:      ld      a,(EPSQ)
        cp      l
        jr      nz,4F
        ld      a,b                     ; en passant: flag 80h, score 47h
        ld      (de),a
        inc     e                       ; INC E inside the 4-byte-aligned entry, INC DE at its end
        ld      a,l
        ld      (de),a
        inc     e
        ld      a,80h
        ld      (de),a
        inc     e
        ld      a,47h
        ld      (de),a
        inc     de
4:
        ENDM

; PCAPQ step: a capture onto the last rank, promoting to a queen (flag 7,
; score 8 x victim + 3Fh + 60h)
        MACRO   PCAPQ step
        ld      a,b
        add     a,step
        ld      l,a
        ld      a,(hl)
        or      a
        jr      z,1F
        and     88h
        cp      c
        jr      nz,1F
        ld      a,b
        ld      (de),a
        inc     e
        ld      a,l
        ld      (de),a
        inc     e
        ld      a,7
        ld      (de),a
        inc     e
        ld      a,(hl)
        and     7
        add     a,a
        add     a,a
        add     a,a
        add     a,9Fh                   ; 8 x victim + 3Fh + 60h: the capture's score plus the
        ld      (de),a                  ; queening bonus (3Fh = 40h - pawn type 1)
        inc     de
1:
        ENDM

; PPUSHQ step: the queening push to an empty B + step (flag 7; score PQSC's)
        MACRO   PPUSHQ step
        ld      a,b
        add     a,step
        ld      l,a
        ld      a,(hl)
        or      a
        jr      nz,1F
        ld      a,b
        ld      (de),a
        inc     e
        ld      a,l
        ld      (de),a
        inc     e
        ld      a,7
        ld      (de),a
        inc     e
        call    PQSC
        ld      (de),a
        inc     de
1:
        ENDM

;------------------------------------------------------------------------------
; PQSC - the order score of a queening push, as CalcSim Chess C64 gives it
;
; CalcSim Chess C64 stores a queening push found by its captures-only loop through the
; quiet path: killer 1 (from, to) 38h, killer 2 37h, else (FHIST) the history
; byte of the row HCUR names, else 0; then + 60h. HCUR is not this pawn's
; row: CalcSim Chess C64's captures-only loop does not patch its history operand, so it
; reads the row of the last piece of the last full generation (GEN, GENONE).
; Until 11 Dec 2026 GENC stored a flat 60h without the killer test, a latent
; difference from every CalcSim Chess C64 core since staged generation that no test
; position had reached; porting the history heuristic exposed it.
;
;   In:       B = from, L = to, H = BRDH, KIL1/KIL2, HCUR.
;   Out:      A = the order score.
;   Keeps:    BC, DE, HL.  Clobbers: F.
;------------------------------------------------------------------------------
PQSC:   push    hl
        ld      a,(KIL1)
        cp      b
        jr      nz,.k2
        ld      a,(KIL1+1)
        cp      l
        ld      a,38h
        jr      z,.q
.k2:    ld      a,(KIL2)
        cp      b
        jr      nz,.h
        ld      a,(KIL2+1)
        cp      l
        ld      a,37h
        jr      z,.q
.h:
        IF FHIST
        ld      a,(HCUR)                ; the stale row's byte at 'to'
        or      l
        ld      l,a
        ld      a,(HCUR+1)
        ld      h,a
        ld      a,(hl)
        ELSE
        xor     a
        ENDIF
.q:     add     a,60h
        pop     hl
        ret

;------------------------------------------------------------------------------
; GENC - the captures and queening pushes of the side to move, from MVPUT
;
;   In:       STM, the position, MVPUT.
;   Out:      the entries; MVPUT = the new end.
;   Clobbers: AF, BC, DE, HL, IX.
;   Cycles (12 Dec 2026, depth 4, 37 positions, 111,630 nodes, per search
;   node): GCSLOT 812 T-states on the Z80 / 278 cycles on the R800, GCNEXT
;   254 / 83; the handlers GCN 320, GCB 317, GCPB 292, GCQ 287, GCR 285,
;   GCPW 278, GCK 191 T on the Z80 (89-101 cycles each on the R800).
;------------------------------------------------------------------------------
        IF !FGCU
        NOCROSS 14, 33                  ; the slot loop, GCSLOT .. GCLEND, in one DRAM row
GENC:   ld      de,(MVPUT)
        ld      a,(STM)
        add     a,a
        ld      ixl,a                   ; IXL = the side's first slot (0, 16)
        rrca
        xor     8
        ld      c,a                     ; C = the enemy's colour
GCSLOT: ld      a,ixl
        ld      l,a
        ld      h,PLISTH
        ld      a,(hl)
        cp      0CCh
        jr      z,GCNEXT                ; captured
        ld      b,a                     ; B = from
        ld      l,a
        ld      h,BRDH
        ld      a,(hl)
        add     a,a                     ; 2 x code: an own piece's colour bit picks GCT's half
        ld      l,a
        ld      h,GCT >> 8
        ld      a,(hl)
        inc     l
        ld      h,(hl)
        ld      l,a
        jp      (hl)
GCNEXT: inc     ixl
        ld      a,ixl                   ; the side's 16 slots: done when the slot number's low
        and     0Fh                     ; nibble wraps to 0 (slots 0-15 or 16-31)
        jp      nz,GCSLOT
GCLEND: ld      (MVPUT),de
        ret
        ASSERT  (GCSLOT >> 8) == ((GCLEND - 1) >> 8), "GENC's slot loop crosses a DRAM row (NOCROSS)"
        ENDIF

        IF FGCX
; (FGCX) The same squares in the same order, with one test for "an enemy stands there": C holds the enemy's pawn code
; (1 or 9), so code - C is 0 .. 6 for his pieces alone, and empty squares, own pieces and the edge (80h) all fail one
; compare: 25 T a square instead of 23 (empty) or 41 (own, edge). The stores stand behind the handler. A pawn asks for
; en passant only on the rank where it can take so; the others' empty squares cost no look at EPSQ. 260 bytes less.
; XSTEP step, store: the square B + step; an enemy there: to the store (XHIT), which comes back
        MACRO   XSTEP step, store
        IF FRI2 && step = 1
        ld      l,b
        inc     l
        ELSE
        ld      a,b
        add     a,step
        ld      l,a
        ENDIF
        ld      a,(hl)
        sub     c
        cp      7
        jr      c,store
        ENDM
; XSTEPR, XSTEPL: XSTEP two files right or left of the step before (FRI2)
        MACRO   XSTEPR step, store
        HOPR    b, step
        ld      a,(hl)
        sub     c
        cp      7
        jr      c,store
        ENDM
        MACRO   XSTEPL step, store
        HOPL    b, step
        ld      a,(hl)
        sub     c
        cp      7
        jr      c,store
        ENDM
; STCR base: STC as a routine
        MACRO   STCR base
        STC     base
        ret
        ENDM
; XRAY step, base: CRAY with the range test
        MACRO   XRAY step, base
        ld      l,b
1:      RSTEP   step
        ld      a,(hl)
        or      a
        jr      z,1B
        sub     c
        cp      7
        JRF      nc,2F
        STC     base
2:
        ENDM
; XPEP step: PCAP, the way with en passant
        MACRO   XPEP step
        ld      a,b
        add     a,step
        ld      l,a
        ld      a,(hl)
        or      a
        jr      nz,3F
        ld      a,(EPSQ)
        cp      l
        call    z,GCEP
        jr      4F
3:      sub     c
        cp      7
        call    c,GCSP
4:
        ENDM
; XPQ step: PCAPQ
        MACRO   XPQ step
        ld      a,b
        add     a,step
        ld      l,a
        ld      a,(hl)
        sub     c
        cp      7
        call    c,GCSQ
        ENDM
; XPUSH step: PPUSHQ
        MACRO   XPUSH step
        ld      a,b
        add     a,step
        ld      l,a
        ld      a,(hl)
        or      a
        ret     nz
        call    GCFT
        ld      a,7
        ld      (de),a
        inc     e
        call    PQSC
        ld      (de),a
        inc     de
        ret
        ENDM

GCN:    ld      h,BRDH                  ; knight (base 40h - 2)
        XSTEP   21h, .s1
.r1:    XSTEPL  1Fh, .s2
.r2:    XSTEP   12h, .s3
.r3:    XSTEP   0Eh, .s4
.r4:    XSTEP   0F2h, .s5
.r5:    XSTEP   0EEh, .s6
.r6:    XSTEP   0E1h, .s7
.r7:    XSTEPL  0DFh, .s8
        ret
.s1:    call    GCSN
        jr      .r1
.s2:    call    GCSN
        jr      .r2
.s3:    call    GCSN
        jr      .r3
.s4:    call    GCSN
        jr      .r4
.s5:    call    GCSN
        jr      .r5
.s6:    call    GCSN
        jr      .r6
.s7:    call    GCSN
        jr      .r7
.s8:
GCSN:   STCR    3Eh
GCK:    ld      h,BRDH                  ; king (40h - 3)
        XSTEP   01h, .s1
.r1:    XSTEPL  0FFh, .s2
.r2:    XSTEP   10h, .s3
.r3:    XSTEP   0F0h, .s4
.r4:    XSTEP   11h, .s5
.r5:    XSTEPL  0Fh, .s6
.r6:    XSTEP   0EFh, .s7
.r7:    XSTEPR  0F1h, .s8
        ret
.s1:    call    GCSK
        jr      .r1
.s2:    call    GCSK
        jr      .r2
.s3:    call    GCSK
        jr      .r3
.s4:    call    GCSK
        jr      .r4
.s5:    call    GCSK
        jr      .r5
.s6:    call    GCSK
        jr      .r6
.s7:    call    GCSK
        jr      .r7
.s8:
GCSK:   STCR    3Dh
GCB:    ld      h,BRDH                  ; bishop (40h - 5)
        XRAY    11h, 3Bh
        XRAY    0Fh, 3Bh
        XRAY    0EFh, 3Bh
        XRAY    0F1h, 3Bh
        ret
GCR:    ld      h,BRDH                  ; rook (40h - 6)
        XRAY    01h, 3Ah
        XRAY    0FFh, 3Ah
        XRAY    10h, 3Ah
        XRAY    0F0h, 3Ah
        ret
GCQ:    ld      h,BRDH                  ; queen (40h - 7)
        XRAY    01h, 39h
        XRAY    0FFh, 39h
        XRAY    10h, 39h
        XRAY    0F0h, 39h
        XRAY    11h, 39h
        XRAY    0Fh, 39h
        XRAY    0EFh, 39h
        XRAY    0F1h, 39h
        ret
GCPW:   ld      h,BRDH                  ; white pawn
        ld      a,b
        cp      40h
        jr      nc,GCSP.hi
        XSTEP   0Fh, .s1
.r1:    XSTEPR  11h, .s2
        ret
.s1:    call    GCSP
        jr      .r1
.s2:
GCSP:   STCR    3Fh
.hi:    cp      60h
        jr      nc,.p7                  ; its 7th rank: captures queen, and the push is a queening
        XPEP    0Fh
        XPEP    11h
        ret
.p7:    XPQ     0Fh
        XPQ     11h
        XPUSH   10h
GCPB:   ld      h,BRDH                  ; black pawn
        ld      a,b
        cp      40h
        jr      c,.lo
        XSTEP   0EFh, .s1
.r1:    XSTEPR  0F1h, .s2
        ret
.s1:    call    GCSP
        jr      .r1
.s2:    jp      GCSP
.lo:    cp      20h
        jr      c,.p7
        XPEP    0EFh
        XPEP    0F1h
        ret
.p7:    XPQ     0EFh
        XPQ     0F1h
        XPUSH   0F0h
; GCFT: from and to into the entry
GCFT:   ld      a,b
        ld      (de),a
        inc     e
        ld      a,l
        ld      (de),a
        inc     e
        ret
; GCEP: en passant: flag 80h, score 47h
GCEP:   call    GCFT
        ld      a,80h
        ld      (de),a
        inc     e
        ld      a,47h
        ld      (de),a
        inc     de
        ret
; GCSQ: a capture that promotes to a queen: flag 7, score 8 x victim + 3Fh + 60h
GCSQ:   call    GCFT
        ld      a,7
        ld      (de),a
        inc     e
        ld      a,(hl)
        and     7
        add     a,a
        add     a,a
        add     a,a
        add     a,9Fh
        ld      (de),a
        inc     de
        ret
        ELSE
GCN:    ld      h,BRDH                  ; knight (base 40h - 2)
        CSTEP   21h, 3Eh                ; the knight's eight steps, unrolled in DIRS/KNOFF order
        CSTEP   1Fh, 3Eh
        CSTEP   12h, 3Eh
        CSTEP   0Eh, 3Eh
        CSTEP   0F2h, 3Eh
        CSTEP   0EEh, 3Eh
        CSTEP   0E1h, 3Eh
        CSTEP   0DFh, 3Eh
        GCEND
GCK:    ld      h,BRDH                  ; king (40h - 3)
        CSTEP   01h, 3Dh
        CSTEP   0FFh, 3Dh
        CSTEP   10h, 3Dh
        CSTEP   0F0h, 3Dh
        CSTEP   11h, 3Dh
        CSTEP   0Fh, 3Dh
        CSTEP   0EFh, 3Dh
        CSTEP   0F1h, 3Dh
        GCEND
GCB:    ld      h,BRDH                  ; bishop (40h - 5)
        CRAY    11h, 3Bh
        CRAY    0Fh, 3Bh
        CRAY    0EFh, 3Bh
        CRAY    0F1h, 3Bh
        GCEND
GCR:    ld      h,BRDH                  ; rook (40h - 6)
        CRAY    01h, 3Ah
        CRAY    0FFh, 3Ah
        CRAY    10h, 3Ah
        CRAY    0F0h, 3Ah
        GCEND
GCQ:    ld      h,BRDH                  ; queen (40h - 7)
        CRAY    01h, 39h
        CRAY    0FFh, 39h
        CRAY    10h, 39h
        CRAY    0F0h, 39h
        CRAY    11h, 39h
        CRAY    0Fh, 39h
        CRAY    0EFh, 39h
        CRAY    0F1h, 39h
        GCEND
GCPW:   ld      h,BRDH                  ; white pawn
        ld      a,b
        and     0F0h                    ; a pawn on its 7th rank (row 60h): captures queen, and
        cp      60h                     ; the push is a queening; below it captures only
        jr      z,.p7
        PCAP    0Fh
        PCAP    11h
        GCEND
.p7:    PCAPQ   0Fh
        PCAPQ   11h
        PPUSHQ  10h
        GCEND
GCPB:   ld      h,BRDH                  ; black pawn
        ld      a,b
        and     0F0h
        cp      10h
        jr      z,.p7
        PCAP    0EFh
        PCAP    0F1h
        GCEND
.p7:    PCAPQ   0EFh
        PCAPQ   0F1h
        PPUSHQ  0F0h
        GCEND
        ENDIF

        IF FGENQ
        INCLUDE "genq.asm"               ; the quiet stage's generator (2026.2), in GCT's ALIGN gap
        ENDIF
        IF FSEU && !FSEG
;------------------------------------------------------------------------------
; SEESL (FSEU) - SEELVA's test of one piece: A = its square, E = the target, B = the best value so far.
; Out: B and SEEBS updated when it attacks and is cheaper; a pawn ends SEELVA at once (its return address is
; dropped: A = 1, C = the square, carry set, back to SEELVA's caller). Clobbers A, C, D, H, L.
;------------------------------------------------------------------------------
SEESL:  ld      c,a                     ; C = its square
        sub     e
        add     a,77h
        ld      l,a                     ; L = the vector's index (DIRT's too)
        ld      h,ATKH
        ld      a,(hl)
        or      a
        ret     z                       ; no piece of any kind attacks along this vector
        ld      d,a                     ; D = the kinds that do
        push    hl                      ; (H = ATKH, L = the vector's index)
        ld      l,c
        ld      h,BRDH
        ld      a,(hl)                  ; its code (0: emptied by the exchange)
        add     a,0F0h
        ld      l,a
        ld      h,ATKH
        ld      a,(hl)                  ; the code's bit
        pop     hl
        and     d
        ret     z                       ; its kind does not attack along this vector
        and     70h
        jr      z,.hit                  ; a pawn, knight or king: attacks
        ld      h,DIRTH                 ; a slider: the squares between empty?
        ld      d,(hl)                  ; D = the step from the target towards C
        ld      h,BRDH
        ld      a,e
.w1:    add     a,d
        cp      c
        jr      z,.hit                  ; the line is empty
        ld      l,a
        ld      a,(hl)
        or      a
        ld      a,l
        jr      z,.w1
        ret                             ; blocked
.hit:   ld      l,c                     ; its value (SEEVS)
        ld      h,BRDH
        ld      a,(hl)
        or      8
        ld      l,a
        inc     h
        ld      a,(hl)
        cp      b
        ret     nc                      ; not cheaper than the best so far
        ld      b,a
        dec     a
        jr      z,.yp                   ; a pawn: none cheaper
        ld      a,c
        ld      (SEEBS),a
        ret
.yp:    pop     hl                      ; (SEELVA's return into its slot list)
        inc     a                       ; A = 1, C = its square
        scf
        ret
        ENDIF
        IF FEVF
;------------------------------------------------------------------------------
; EVF (FEVF) - can this move be legal for a side in check? HL = its entry (from, to, flag).
;
; A move by any piece but the king ends a check only by taking the checker or by standing between it and the
; king; either square lies on one of the king's eight lines or a knight's step from it (a knight checker). ATK at
; to - king + 77h is 0 exactly for the other squares, so such a move is illegal whatever gives check (two
; checkers included), and the search skips it before MAKE instead of making it for ILLEG to reject: the same
; moves are searched, in the same order. King moves and e.p. are left to ILLEG.
;   Out:      Z: skip (illegal); NZ: make it.  Clobbers AF, DE, HL.
;------------------------------------------------------------------------------
        IF FEVL
EVF:    ld      e,(hl)                  ; E = from
        inc     l
        ld      d,(hl)                  ; D = to
        inc     l
        ld      a,(hl)
        or      a
        ret     m                       ; e.p. (NZ)
        ld      b,a                     ; B = the flag
        ld      h,BRDH
        ld      l,e
        ld      c,(hl)                  ; C = the mover
        ld      a,c
        jp      EVFT
        ELSE
EVF:    ld      e,(hl)                  ; E = from
        inc     l
        ld      d,(hl)                  ; D = to
        inc     l
        ld      a,(hl)
        or      a
        ret     m                       ; e.p. (NZ)
        IF FKPM
        ld      b,a                     ; (the flag)
        ENDIF
        ld      h,BRDH
        ld      l,e
        ld      a,(hl)
        and     7
        cp      3
        jr      z,.nz                   ; a king move
        ld      a,(STM)
        add     a,a
        ld      l,a
        ld      h,PLISTH
        ld      a,d
        sub     (hl)                    ; to - the king's square
        add     a,77h
        ld      l,a
        ld      h,ATKH
        ld      a,(hl)
        or      a
        ret
        IF FKPM
.nz:    ld      a,b                     ; castling: NZ, ILLEG's
        or      a
        ret     nz
        ld      b,(hl)                  ; the king off his square, so that he does not shade 'to' behind him
        ld      (hl),a
        push    bc
        push    hl
        ld      a,d
        call    ATTOPP
        pop     hl
        pop     bc
        ld      (hl),b
        dec     a                       ; attacked (A was 1): Z, else NZ
        ELSE
.nz:    or      a                       ; (A = 3)
        ENDIF
        ret
        ENDIF
; QSEVF (FEVF): QSPRN's move in check: skipped when EVF finds it illegal, else made.
        IF FEVL
; ILLEGS: ILLEG for the search, where EVF has tested the king's moves and the evasions but for castling and e.p.
ILLEGS: ld      a,(INCHK)
        rra
        JOFT    nc,.nc
        ld      a,ixl                   ; an evasion: EVF has tested it, but for e.p.
        rla
        jr      c,ILKG
        xor     a
        ret
.nc:
        ld      a,ixh
        and     7
        cp      3
        jp      nz,ILNK
        ld      a,ixl
        or      a
        ret     z                       ; (A = 0)
ILKG:   ld      a,(STM)
        ld      (ATBY),a
        xor     8
        add     a,a
        ld      l,a
        ld      h,PLISTH
        ld      a,(hl)
        jp      ATTKD
        ENDIF
        IF FKPM
QSKG:   dec     e                       ; E = the attacker's rank: 1 a king
        jp      nz,SRQMK
        ENDIF
QSEVF:  ld      hl,(MVCUR)
        call    EVF
        jp      z,SRNEXT
        jp      SRQMK
        ENDIF
        IF FNDI
        ASSERT  FCOLD
        IF !(FCKR && MACH = 2)
ELAPS:  ELAPSB
        ENDIF
        ENDIF
        INCLUDE "pmk.asm"
        IF FPMK
        PMKB
        ENDIF
        IF FGAP                         ; (search.asm's routines, from behind GCT: the window gains their bytes)
HLAST:  HLASTB
        IF !FRIN
MVREST: MVRESTB
        ENDIF
RSORT:  RSORTB
        ELSEIF FFUT                     ; (FUTR took its place)
RSORT:  RSORTB
        ENDIF
        IF FASK && MACH = 2
        ASKBB                           ; (ask.asm)
        ENDIF
        IF FOVM && FAVD                 ; (avoid.asm's, once a THINK; the key generator, once a start; ENG_BOARD)
        AVOIDB
        ZRNDB
        ZINITB
        ENGBRDB
        ENDIF
GAPEND:                                 ; the gap's first free byte (GCT follows at the next page)
        ASSERT  $ <= GCT, "the code in GCT's ALIGN gap overflows it"
; the handler per type (0-7), white's half then black's; page aligned: GCSLOT
; forms the low byte as 2 x code (the code's colour bit 3 is the half,
; since GENC visits only the side's own pieces; before, 2 x type + IXH)
        ALIGN   256
        IF FGCJ
; (FGCJ) The handlers as a table of JP instructions, 4 bytes a code: GCDISP jumps into it with 4 x code in L
; (one table read and one JP instead of two table reads and JP (HL)).
GCT:
GCJ_    DEFL    0
        DUP     16
        IF (GCJ_ & 7) = 1
        IF GCJ_ & 8
        jp      GCPB
        ELSE
        jp      GCPW
        ENDIF
        ELSE
        IF (GCJ_ & 7) = 2
        jp      GCN
        ELSE
        IF (GCJ_ & 7) = 3
        jp      GCK
        ELSE
        IF (GCJ_ & 7) = 5
        jp      GCB
        ELSE
        IF (GCJ_ & 7) = 6
        jp      GCR
        ELSE
        IF (GCJ_ & 7) = 7
        jp      GCQ
        ELSE
        ret                             ; (no piece: code 0, 4, 8, 12)
        nop
        nop
        ENDIF
        ENDIF
        ENDIF
        ENDIF
        ENDIF
        ENDIF
        nop
GCJ_    DEFL    GCJ_ + 1
        EDUP
        ELSE
GCT:    DW      GCNEXT, GCPW, GCN, GCK, GCNEXT, GCB, GCR, GCQ
        DW      GCNEXT, GCPB, GCN, GCK, GCNEXT, GCB, GCR, GCQ
        ENDIF

        IF FGCU
; (FGCU) The slot loop unrolled: IX = the side's first slot in PLIST, and each of the 16 slots is one LD A,(IX+k),
; a compare with the captured mark and a conditional CALL of GCDISP, which jumps to the type's handler; the
; handlers end with RET. A captured slot costs 40 Z80 T instead of 91, a live one 133 instead of 174 (the loop's
; IXL counter and its jumps are gone). The slots, the steps and the entries are those of the loop: the same list.
        IF FCEL
GENC:   ld      de,0
        ELSE
GENC:   ld      de,(MVPUT)
        ENDIF
        ld      a,(STM)
        add     a,a
        ld      ixl,a                   ; IX = PLIST + the side's first slot (0, 16)
        ld      ixh,PLISTH
        rrca
        xor     8
        IF FGCX
        inc     a                       ; (FGCX) C = the enemy's pawn
        ENDIF
        ld      c,a                     ; C = the enemy's colour
GCK_    DEFL    0
        DUP     16
        ld      a,(ix+GCK_)
        IF FGNQ
        or      a
        call    p,GCDISP                ; (0CCh: captured)
        ELSE
        cp      0CCh
        ENDIF
        IF !FGNQ
        call    nz,GCDISP               ; a piece on the board: its handler
        ENDIF
GCK_    DEFL    GCK_ + 1
        EDUP
        ld      (MVPUT),de
        ret
GCDISP: ld      b,a                     ; B = from
        ld      l,a
        ld      h,BRDH
        ld      a,(hl)
        IF FGCJ
        add     a,a
        add     a,a                     ; 4 x code: the code's JP in GCT
        ld      l,a
        ld      h,GCT >> 8
        jp      (hl)
        ELSE
        add     a,a                     ; 2 x code: an own piece's colour bit picks GCT's half
        ld      l,a
        ld      h,GCT >> 8
        ld      a,(hl)
        inc     l
        ld      h,(hl)
        ld      l,a
        jp      (hl)
        ENDIF
GCNEXT: ret                             ; (GCT's empty types)
        ENDIF
