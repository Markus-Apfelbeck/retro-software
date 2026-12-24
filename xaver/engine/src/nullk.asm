;==============================================================================
; CalcSim Chess MSX: the null move's key and side update (FNULL)
;
; Assembled in ZB2's page 0 after SEE when FSEE is on (core.asm: the main code
; window 0100h-2FFFh is full), else after CHILD in search.asm.
;==============================================================================

;------------------------------------------------------------------------------
; NULLK: apply (or take back) a pass to the Zobrist key and the side to move.
;
; A pass touches three of ZCE4's key components (zobrist.asm, the CalcSim Chess C64 key
; layout since B2): the old e.p. file leaves the key, the "no e.p." entry
; (16 + 12, since 0CCh AND 15 = 12) enters it, and the side entry (32)
; toggles. Because XOR is its own inverse, one routine does and undoes the
; pass, provided EPSQ holds the same square both times. The caller therefore
; clears EPSQ only after the first call and restores it before the second.
; Pushing ZK instead would have been faster but 16 bytes larger, and on
; 12 Dec 2026 bytes were the scarcer resource.
;
; In:       EPSQ = the e.p. square before the pass (or 0CCh).
; Out:      ZK updated; STM flipped (0 <-> 8).
; Clobbers: A, HL, flags.
; Cost:     about 670 T on the Z80 (three ZCEX at 173 T), M1 waits not
;           counted; twice per null move, against a null search of at least
;           one node.
;------------------------------------------------------------------------------
NULLK:  ld      a,(EPSQ)                ; the old e.p. entry: 16 + file
        IF FMKV
        call    ZCEP
        ELSE
        and     15
        or      16
        call    ZCEX
        ENDIF
        ld      a,16 + 12               ; the "none" entry (0CCh AND 15 = 12)
        call    ZCEX
        ld      a,32                    ; the side to move
        call    ZCEX
        jp      MAKE.mk9                ; STM ^= 8 (MAKE's own tail)
