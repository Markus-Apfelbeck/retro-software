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
EVF:    ld      e,(hl)                  ; E = from
        inc     l
        ld      d,(hl)                  ; D = to
        inc     l
        ld      a,(hl)
        or      a
        ret     m                       ; e.p. (NZ)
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
.nz:    or      a                       ; (A = 3)
        ret
; QSEVF (FEVF): QSPRN's move in check: skipped when EVF finds it illegal, else made.
QSEVF:  ld      hl,(MVCUR)
        call    EVF
        jp      z,SRNEXT
        jp      SRQMK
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
GENC:   ld      de,(MVPUT)
        ld      a,(STM)
        add     a,a
        ld      ixl,a                   ; IX = PLIST + the side's first slot (0, 16)
        ld      ixh,PLISTH
        rrca
        xor     8
        ld      c,a                     ; C = the enemy's colour
GCK_    DEFL    0
        DUP     16
        ld      a,(ix+GCK_)
        cp      0CCh
        call    nz,GCDISP               ; a piece on the board: its handler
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
