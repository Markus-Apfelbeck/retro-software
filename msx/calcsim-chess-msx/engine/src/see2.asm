;==============================================================================
; see2.asm - the helpers of the static exchange evaluation (see.asm)
;
; Three routines: SEELVA finds the next capturer (the least valuable attacker),
; SEEATK decides whether one piece attacks the target, SEEBK backs the gain
; list up into the exchange's value. They were carried over from CHESS64-2026's
; 6510 SEE on 11 Dec 2026 with the rest of SEE, and are tested with it: equal
; trees on the 6510 and the Z80 (see.asm's header has the measurements).
;
; Placement. The code fills the gap that genc.asm's ALIGN 256 leaves before
; its page-aligned table GCT: bytes that were padding before. The engine's
; program area (0100h-3CFFh) had about 42 bytes left after SEE went in, so
; every byte of padding that could hold code was used.
;==============================================================================

        IF FSEE
;------------------------------------------------------------------------------
; SEELVA - the least valuable attacker of the target, for the side to capture
;
; Flips the side in IYH (SEE calls it once per capture, so the sides alternate),
; then walks that colour's 16 piece-list slots (PLIST, 0CCh marks a captured
; piece) and keeps the cheapest piece that attacks the target SEET on the board
; as it now stands (capturers already used are off BRD, which uncovers
; x-rays). Only pieces cheaper than the best so far are tested with SEEATK, and
; a pawn ends the walk at once: nothing is cheaper. Ties go to the first slot,
; as on the 6510, so both engines pick the same capturer.
;
;   In:       IYH = the side that captured last (0 White, 8 Black); SEET; BRD.
;   Out:      carry set: C = the attacker's square, A = its value (SEEVAL);
;             carry clear: no attacker. IYH = the side to capture now.
;   Clobbers: AF, BC, DE, HL, IX.
;   Cycles:   on the MSX's Z80, M1 waits included: the victim's slot 45 T, a
;             captured piece's 61 T; a piece not cheaper than the best so far
;             164 T plus SEEV's body; a cheaper one adds SEEATK. At most 16
;             slots are walked.
SEELVA: ld      ixh,0FFh
        ld      a,(SEET)
        ld      e,a                     ; E = the target
        ld      a,iyh
        xor     8
        ld      iyh,a
        add     a,a
        ld      l,a                     ; slot 0 or 16
        ld      h,PLISTH
        ld      b,16
.l1:    ld      a,(hl)
        cp      e
        jr      z,.nx                   ; the victim
        cp      0CCh
        jr      z,.nx                   ; captured
        ld      c,a                     ; C = its square
        push    hl
        ld      l,a
        ld      h,BRDH
        ld      a,(hl)
        or      a
        jr      z,.nxp                  ; emptied by the exchange
        ld      d,a                     ; D = its code
        call    SEEV
        cp      ixh
        jr      nc,.nxp                 ; not cheaper than the best so far
        push    af
        call    SEEATK
        pop     hl                      ; H = its value
        jr      nc,.nxp
        ld      a,h
        ld      ixh,a
        ld      ixl,c
        dec     h
        jr      z,.yp                   ; a pawn: none cheaper
.nxp:   pop     hl
.nx:    inc     l
        djnz    .l1
        ld      a,ixh
        cp      0FFh
        ret     z                       ; (NC) none
        DB      0FEh                    ; (CP n: skips the POP HL)
.yp:    pop     hl
        ld      a,ixh
        ld      c,ixl
        scf
        ret


;------------------------------------------------------------------------------
; SEEATK - does the piece of code D on square C attack the target square E?
;
; One table look-up answers the geometry for every piece kind: ATK, indexed by
; the 0x88 difference from - target + 77h (built by ATKINI and shared with the
; check test CHKQ), holds a bit for each piece code that can attack along that
; vector on an empty board; ATK[0F0h + code] gives the code's own bit. Pawns,
; knights and kings are then decided; a slider walks from the target towards C
; through DIRT's step and must find every square between empty. The 6510 walks
; from C instead; the squares tested are the same, so the result is the same.
;
;   In:       D = the piece code, C = its square, E = the target; BRD.
;   Out:      carry set if it attacks.
;   Keeps:    B, C, E.
;   Clobbers: AF, D, HL.
;   Cycles:   on the MSX's Z80, M1 waits included: 82 T when the vector does
;             not fit the piece; 101 T for a pawn, knight or king that attacks;
;             a slider 151 T plus 57 T per empty square between.
SEEATK: ld      a,d
        add     a,0F0h
        ld      l,a
        ld      h,ATKH
        ld      d,(hl)                  ; D = the code's bit
        ld      a,c
        sub     e
        add     a,77h
        ld      l,a
        ld      a,(hl)
        and     d
        ret     z                       ; (NC) not along this vector
        and     70h
        scf
        ret     z                       ; a pawn, knight or king: attacks
        ld      h,DIRTH
        ld      d,(hl)                  ; D = the step from the target towards C
        ld      h,BRDH
        ld      a,e
.w1:    add     a,d
        cp      c
        scf
        ret     z                       ; the line is empty
        ld      l,a
        ld      a,(hl)
        or      a
        ld      a,l
        jr      z,.w1
        ret                             ; (NC: OR A) blocked


;------------------------------------------------------------------------------
; SEEBK - back the gain list up into the exchange's value (the swap algorithm's
; second half)
;
; From the deepest entry down to gain[0]: gain[d-1] = -max(-gain[d-1], gain[d]),
; that is, the side to move at depth d-1 either stops (keeping -gain[d-1]) or
; captures (getting gain[d]), whichever is better for it. The comparison is
; signed in 8 bits; the Z80 tests it with the P/V flag after SUB (overflow
; flips the sign), the exact counterpart of the 6510's "SBC; BVC; EOR #$80", so
; overflowing gains resolve the same way on both processors.
;
;   In:       SEEP = the low byte of the deepest gain's address; the list SEEG.
;   Out:      A = gain[0], the exchange's value; S flag set if negative.
;   Clobbers: AF, BC, E, HL; the list is overwritten.
;   Cycles:   95 to 108 T per entry backed up on the MSX's Z80.
SEEBK:
        ld      hl,SEEP
        ld      l,(hl)
        ld      a,l
        sub     SEEG & 0FFh
        jr      z,.s5
        ld      b,a
.s4:    ld      c,(hl)                  ; C = gain[d]
        dec     l
        xor     a
        sub     (hl)
        ld      e,a                     ; E = -gain[d-1]
        sub     c                       ; -gain[d-1] >= gain[d] (signed)?
        jp      po,.s4v
        xor     80h
.s4v:   jp      p,.s4k
        ld      e,c                     ; else gain[d]
.s4k:   ld      a,e
        neg
        ld      (hl),a
        djnz    .s4
.s5:    ld      a,(SEEG)
        or      a
        ret
        ENDIF
