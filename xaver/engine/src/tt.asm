;==============================================================================
; tt.asm - the transposition table
;
; Purpose. Positions reached by different move orders are searched once: the
; table remembers, per position key, the depth searched, the score with its
; bound and the best move [1]. A stored move is tried first even when the
; depth is too small for a cut-off, which is most of the table's value at the
; short depths an 8-bit machine reaches.
;
; Layout (CalcSim Chess C64's "TT v2"). 256 buckets of two slots: slot 0
; depth-preferred, slot 1 always replaced. Seven byte planes; plane f of slot
; s at page B + 2 f + s, the bucket (key byte 0) is L, so one INC H INC H
; steps to the next plane of the same slot and no address is ever multiplied.
; Depth byte: depth (bits 0-4, capped at 31) | bound << 5 (20h upper, 40h
; lower, 60h exact; 0 = empty) | age << 7 (TTGEN bit 0). The check is key
; bytes 2 and 3. Scores are biased by 8000h; mate scores (below 6891h or from
; 9770h) are stored relative to the node (score -/+ PLY) and turned back on a
; probe.
;
; Widened into the mapper (10-11 Dec 2026). Key byte 1, unused by CalcSim Chess C64's
; table, picks the mapper segment and the sub-table:
;   segment = ESEGL[key byte 1 AND TTSM]       (TTSM = 0, 1, 3, 7 or 15; the
;             engine's segment list, api.asm SEGALL)
;   B       = TTBH + (key byte 1 AND TTJM)     (TTJM = 0 or 30h: four
;             sub-tables of 16 pages in the segment; 14 used, 2 spare)
; TTFIND selects the segment (one OUT (FEh), about 40 T a probe: +0.2 % per
; node) and leaves B in TTHB. With TTSM = TTJM = 0 this is CalcSim Chess C64's table
; byte for byte in behaviour: one table of 3.5 KB at 8000h, node-identical to
; the 6510 engine. ENG_INIT widens it on a real mapper: each segment holds
; 2,048 entries (4 x 256 buckets x 2), up to 16 segments (32,768 entries,
; 256 KB): 2 segments on a 128 KB MSX2, 8 on a 256 KB turbo R, 16 on a 512 KB
; machine. The index bits of byte 1 are not in the check: the index already
; separates them, so the false-hit rate falls as the table grows (24 key bits
; compared at 3.5 KB, 30 at 16 segments). A false hit can only offer a wrong
; move, which the TT stage rejects (GENONE), or a wrong bound.
;
; The bound defect (found 10 Dec 2026). Node identity with CalcSim Chess C64 failed on
; one mate position: same move and score, 40,932 nodes against 46,101.
; Tracing both engines move by move led to a table cut-off in the 6510 child
; where the Z80 searched; the stored entries differed only in the bound bits.
; In the 6510 code the node-end store loaded the bound into A and then copied
; ALPHA with a macro that runs through A, so the bound became ALPHA's high
; byte: exact and upper results were stored as lower bounds, and bit 2 landed
; in the age bit. LEO I to III shipped with it; TTBNDFIX = 0 reproduces it for
; the reference builds. The fix, made in both engines, is part of LEO IV and
; of 2026.1 (TTBNDFIX = 1); on the mate set it saves 2-3 % of the nodes, and
; in one traced search the PV read from the table grew from one move to five.
;
; [1] Chess Programming Wiki, "Transposition Table",
;     https://www.chessprogramming.org/Transposition_Table
;==============================================================================

;------------------------------------------------------------------------------
; TTCLR - an empty table (a new game)
;
; The 6510 geometry (TTJM = 0): all 14 pages, as CalcSim Chess C64 clears them. Widened:
; only the depth planes (pages B + 12 and B + 13 of each sub-table, 2 KB a
; segment): a slot is empty when its depth byte is 0, so TTPRB never cuts on
; it and TTSTO treats it as free; the other planes may keep old bytes, whose
; move TTPRB may still offer to the TT stage (validated there, as any stored
; move). Measured on 11 Dec 2026: the full clear made the FS-A1GT spend over
; 300 frames in ENG_INIT; with 16 table segments ENG_INIT went from 8,772,030
; to 3,499,281 T-states (147.0 to 58.7 frames at 60 Hz).
;   Out:      leaves the last table segment in page 2 (ENG_INIT and ENG_THINK
;             put the program's back).
;   Clobbers: AF, BC, DE, HL.
;------------------------------------------------------------------------------
        IF MACH = 2
TTCLR:  ld      a,(TTSM)                ; MACH 2 (TTJM 30h always): segment by segment, ESEGL read with the RAM in
.c1:    push    af
        add     a,ESEGL & 0FFh
        ld      l,a
        ld      h,ESEGL >> 8
        ld      a,(hl)
        SEGOUT
        ld      a,TTBH+12               ; the depth planes of the four sub-tables
.c2:    ld      h,a
        ld      l,0
        ld      d,a
        ld      e,1
        ld      bc,511
        ld      (hl),0
        ldir
        add     a,16                    ; (TTBH C0h: CCh, DCh, ECh, FCh, then 0Ch past FFh; until 2026.3 this compared
        cp      LOW (TTBH+12+64)        ;   with JR C against the truncated 0Ch and cleared sub-table 0 only)
        jr      nz,.c2
        RAMBACK
        pop     af
        sub     1
        jr      nc,.c1
        ret
        ELSE
TTCLR:  ld      a,(TTSM)
.c1:    push    af
        add     a,ESEGL & 0FFh          ; ESEGL[i], i = TTSM .. 0
        ld      l,a
        ld      h,ESEGL >> 8
        ld      a,(hl)
        SEGOUT
        ld      a,(TTJM)
        or      a
        jr      nz,.c3
        ld      hl,TTB                  ; the 6510 geometry: 14 pages
        ld      de,TTB+1
        ld      bc,14 * 256 - 1
        ld      (hl),0
        ldir
        jr      .c4
.c3:    ld      a,TTBH+12               ; widened: the depth planes of the
.c2:    ld      h,a                     ; four sub-tables (B + 12, B + 13)
        ld      l,0
        ld      d,a
        ld      e,1
        ld      bc,511
        ld      (hl),0
        ldir
        add     a,16
        cp      TTBH+12+64
        jr      c,.c2
.c4:    pop     af
        sub     1
        jr      nc,.c1
        ret
        ENDIF

;------------------------------------------------------------------------------
; TTFIND - map ZK's table segment and find ZK's slot
;
;   In:       ZK, TTSM, TTJM, ESEGL.
;   Out:      ZK's segment in page 2; TTHB = ZK's sub-table plane-0 page B;
;             L = the bucket. Carry set and H = the slot's plane-0 page when
;             a slot of ZK's bucket holds ZK's check bytes (slot 0 first);
;             carry clear if none.
;   Keeps:    B, C (TTSTO holds the depth byte and a flag there).
;   Clobbers: AF, DE, HL.
;------------------------------------------------------------------------------
TTFIND: ld      hl,(ZK)                 ; L = key byte 0 (the bucket), H = key byte 1
        IF MACH = 2
        ld      de,(ZK+2)               ; MACH 2: everything from the engine's RAM first (B, the check bytes, their
        ld      (ZKS),de                ; copy for TTSTO), then the table's bank in; the caller puts the RAM back
        ld      a,(TTJM)                ; (RAMBACK) before it reads or writes the engine's RAM
        and     h
        add     a,TTBH
        ld      (TTHB),a
        push    af
        ld      a,(TTSM)
        and     h
        add     a,ESEGL & 0FFh
        ld      e,a
        ld      d,ESEGL >> 8
        ld      a,(de)
        ld      de,(ZK+2)
        SEGOUT
        pop     af
        ld      h,a
        ELSE
        ld      a,(TTSM)                ; the segment: ESEGL[byte 1 AND TTSM]
        and     h
        add     a,ESEGL & 0FFh          ; (no carry: ESEGL's low byte + 15 < 100h)
        ld      e,a
        ld      d,ESEGL >> 8
        ld      a,(de)
        SEGOUT
        ld      a,(TTJM)
        and     h
        add     a,TTBH
        ld      (TTHB),a                ; B, the sub-table's plane-0 page
        ld      h,a
        ld      de,(ZK+2)               ; E = key byte 2, D = key byte 3
        ENDIF
        IF FTTE
; (FTTE, #4710) A slot whose depth byte is 0 is empty and is never found. TTCLR clears only the depth planes in the
; widened geometry, so the other planes hold what RAM held at power-on; their check bytes could match ZK, and the
; leftover move was then tried first, or TTSTO wrote to the other slot: the node order, and so the time a move took,
; depended on that RAM (the Pasopia, 20 Dec 2026: five bytes of plane 0, 10 frames). A stored entry is never 0
; there: TTSTO stores nothing at DEPTH 0, and its bound (1-3) sets bit 5 or 6. 48 T-states more on the way to slot 0.
        ld      a,h
        add     a,12
        ld      h,a                     ; slot 0's depth byte (page B + 12)
        ld      a,(hl)
        or      a
        jr      z,.e1                   ; empty: slot 1
        ld      a,h
        sub     12
        ld      h,a
        ld      a,e
        cp      (hl)                    ; slot 0: check lo (page B) ...
        jr      nz,.e0
        inc     h
        inc     h
        ld      a,d
        cp      (hl)                    ; ... and check hi (page B + 2)
        jr      nz,.e0h
        dec     h
        dec     h
        scf                             ; slot 0 (H = B)
        ret
.e0h:   dec     h
        dec     h
.e0:    ld      a,h
        add     a,13
        ld      h,a                     ; slot 1's depth byte (page B + 13)
        jr      .e2
.e1:    inc     h
.e2:    ld      a,(hl)
        or      a
        ret     z                       ; empty: none (NC)
        ld      a,h
        sub     12
        ld      h,a                     ; slot 1 (page B + 1)
        ld      a,e
        cp      (hl)
        jr      nz,.miss
        inc     h
        inc     h
        ld      a,d
        cp      (hl)
        jr      nz,.miss
        dec     h
        dec     h
        scf                             ; slot 1 (H = B + 1)
        ret
        ELSE
        ld      a,e
        cp      (hl)                    ; slot 0: check lo (page B) ...
        jr      nz,.f1
        inc     h
        inc     h
        ld      a,d
        cp      (hl)                    ; ... and check hi (page B + 2)
        jr      nz,.f0
        dec     h
        dec     h
        scf                             ; slot 0 (H = B)
        ret
.f0:    dec     h
        dec     h
.f1:    inc     h                       ; slot 1 (page B + 1)
        ld      a,e
        cp      (hl)
        jr      nz,.miss
        inc     h
        inc     h
        ld      a,d
        cp      (hl)
        jr      nz,.miss
        dec     h
        dec     h
        scf                             ; slot 1 (H = B + 1)
        ret
        ENDIF
.miss:  or      a
        ret

;------------------------------------------------------------------------------
; TTPRB - probe at a full-width node (after the check extension)
;
; TTBF[PLY] = none; TTMF = the stored move of this position (or none). A
; cut-off needs stored depth >= DEPTH and never happens on the draw score;
; with TTFW 2 (LEO IV) a bound cuts at any window and an exact entry only at a
; null window (BETA = ALPHA + 1); without TTFW only at a null window.
;
;   Out:      carry set and HL = the value (fail-hard: ALPHA, BETA, or the
;             exact score inside the window); carry clear: search the node.
;   Clobbers: AF, BC, DE, HL.
;------------------------------------------------------------------------------
TTPRB:  ld      a,(PLY)
        ld      l,a
        ld      h,TTPLYH
        ld      (hl),0FFh               ; TTBF[PLY]: no move raised alpha yet
        ld      a,0FFh
        ld      (TTMF),a
        ld      a,(TTOFF)               ; no table (API, a 64 KB machine)
        or      a
        ret     nz                      ; (NC)
        TSTKIN
        call    TTFIND
        IF MACH = 2
        jr      c,.hit
        RAMBACK                         ; MACH 2: (keeps the carry)
        TSTKOUT
        ret
.hit:   ld      a,h                     ; the slot's move, score and depth byte into registers, then the RAM
        add     a,4
        ld      h,a
        ld      b,(hl)                  ; B = from
        inc     h
        inc     h
        ld      c,(hl)                  ; C = to
        inc     h
        inc     h
        ld      e,(hl)
        inc     h
        inc     h
        ld      d,(hl)                  ; DE = the stored score
        inc     h
        inc     h
        ld      a,(hl)
        RAMBACK
        TSTKOUT
        ld      (TTD),a
        ld      a,b
        ld      (TTMF),a
        ld      a,c
        ld      (TTMT),a
        ld      a,(TTD)
        ELSE
        ret     nc
        ld      a,h                     ; the slot's move, score and depth byte
        add     a,4
        ld      h,a
        ld      a,(hl)
        ld      (TTMF),a
        inc     h
        inc     h
        ld      a,(hl)
        ld      (TTMT),a
        inc     h
        inc     h
        ld      e,(hl)
        inc     h
        inc     h
        ld      d,(hl)                  ; DE = the stored score
        inc     h
        inc     h
        ld      a,(hl)
        ld      (TTD),a
        ENDIF
        and     1Fh                     ; stored depth >= DEPTH?
        ld      hl,DEPTH
        cp      (hl)
        jp      c,.miss
        IF TTFW = 0
        ld      hl,(ALPHA)              ; a null window?
        inc     hl
        ld      a,(BETA)
        cp      l
        jp      nz,.miss
        ld      a,(BETA+1)
        cp      h
        jp      nz,.miss
        ENDIF
        ld      a,e                     ; never the draw score (path-dependent)
        or      a
        jr      nz,.nd
        ld      a,d
        cp      80h
        jp      z,.miss
.nd:    ex      de,hl                   ; HL = the stored score; mate scores
        ld      bc,6891h                ; back to the root's count
        or      a
        sbc     hl,bc
        add     hl,bc
        jr      nc,.m1
        ld      a,(PLY)                 ; mated: + PLY
        add     a,l
        ld      l,a
        jr      nc,.m3
        inc     h
        jr      .m3
.m1:    ld      bc,9770h
        or      a
        sbc     hl,bc
        add     hl,bc
        jr      c,.m3
        ld      a,(PLY)                 ; mating: - PLY
        ld      c,a
        ld      b,0
        or      a
        sbc     hl,bc
.m3:    ld      a,(TTD)                 ; the bound
        and     60h
        jp      z,.miss
        cp      40h
        jr      z,.low
        jr      c,.up
        IF TTFW = 2
        ld      de,(ALPHA)              ; (TTFW 2) bounds at any window, an exact entry only at a
        inc     de                      ; null window (BETA = ALPHA + 1); CalcSim Chess C64 tests the window
        ld      a,(BETA)                ; before the draw and mate steps, which have no side
        cp      e                       ; effect: the same misses
        jp      nz,.miss
        ld      a,(BETA+1)
        cp      d
        jp      nz,.miss
        ENDIF
        ld      de,(ALPHA)              ; exact: clamped to the window
        ld      a,e
        sub     l
        ld      a,d
        sbc     a,h
        jr      nc,.ra                  ; ALPHA >= score
        ld      de,(BETA)
        ld      a,l
        sub     e
        ld      a,h
        sbc     a,d
        jr      nc,.rb                  ; score >= BETA
        scf
        ret
.low:   ld      de,(BETA)               ; lower bound >= BETA: BETA
        ld      a,l
        sub     e
        ld      a,h
        sbc     a,d
        jp      c,.miss
.rb:    ld      hl,(BETA)
        scf
        ret
.up:    ld      de,(ALPHA)              ; upper bound <= ALPHA: ALPHA
        ld      a,e
        sub     l
        ld      a,d
        sbc     a,h
        jp      c,.miss
.ra:    ld      hl,(ALPHA)
        scf
        ret
.miss:  or      a
        ret

;------------------------------------------------------------------------------
; TTSTO - store bound A (1 upper, 2 lower, 3 exact), score HL, move TTMF/TTMT,
; DEPTH, for ZK
;
; Nothing after an abort or at DEPTH 0. Slot: the one holding this position
; (a missing move then keeps the stored move); else slot 0 when it is from the
; other age or not deeper than DEPTH; else slot 1. With TTBUMP a replaced
; slot-0 entry moves to slot 1 first.
;   Clobbers: AF, BC, DE, HL.
;------------------------------------------------------------------------------
TTSTO:  ld      b,a
        ld      a,(TTOFF)               ; (no table: API, a 64 KB machine)
        ld      c,a
        ld      a,(ABORT)
        or      c
        ret     nz
        ld      a,(DEPTH)
        or      a
        ret     z
        ld      a,b
        rrca
        rrca
        rrca
        and     0E0h                    ; bound << 5 (as the 6510's ASL x 5: A's bits 0-2 to 5-7)
        ld      b,a
        ld      a,(TTGEN)
        rrca
        and     80h                     ; | age << 7
        or      b
        ld      b,a
        ld      a,(DEPTH)
        cp      31
        jr      c,.s0
        ld      a,31
.s0:    or      b
        ld      b,a                     ; B = the depth byte
        ld      de,6891h                ; mate scores relative to this node
        or      a
        sbc     hl,de
        add     hl,de
        jr      nc,.s1
        ld      a,(PLY)
        ld      e,a
        ld      d,0
        or      a
        sbc     hl,de
        jr      .s2
.s1:    ld      de,9770h
        or      a
        sbc     hl,de
        add     hl,de
        jr      c,.s2
        ld      a,(PLY)
        add     a,l
        ld      l,a
        jr      nc,.s2
        inc     h
.s2:    TSTKIN
        push    hl                      ; the score to store
        IF FZKP
        push    bc                      ; (B = the depth byte)
        call    ZKGET                   ; FZKP: ZK is a child's key by now
        pop     bc
        ENDIF
        IF MACH = 2
        ld      a,(DEPTH)               ; MACH 2: the cells read while the table's bank is in, copied to bank 5
        ld      (TTDS),a
        ld      hl,(TTMF)
        ld      (TTMFS),hl
        ENDIF
        ld      c,0                     ; C = 1: the same position
        call    TTFIND
        jr      c,.same
        ld      a,(TTHB)                ; slot 0's depth byte (page B + 12)
        add     a,12
        ld      h,a
        ld      a,(hl)
        xor     b
        jp      m,.w0                   ; the other age: slot 0
        ld      a,(hl)
        and     1Fh
        ld      e,a
        ld      a,(TTDEPR)              ; (DEPTH; MACH 2 its copy)
        cp      e
        IF TTBUMP
        jr      nc,.bump                ; not deeper there: slot 0, its entry to slot 1 first
        ELSE
        jr      nc,.w0                  ; not deeper there: slot 0
        ENDIF
        ld      a,(TTHB)                ; slot 1
        inc     a
        ld      h,a
        jr      .w
        IF TTBUMP
; (TTBUMP, LEO IV; CalcSim Chess C64's TSBMP) slot 0 (same age, not deeper) is replaced by another position: its
; seven planes move to slot 1 first (plane f of slot 1 is one page above slot 0's). An empty slot 0 of the same
; age is copied too, as CalcSim Chess C64 does. L = the bucket.
.bump:  ld      a,(TTHB)
        ld      h,a
        ld      e,7
.b1:    ld      a,(hl)
        inc     h
        ld      (hl),a
        inc     h
        dec     e
        jr      nz,.b1
        ENDIF
.w0:    ld      a,(TTHB)                ; slot 0
        ld      h,a
        jr      .w
.same:  inc     c
.w:     ld      de,(ZKR)                ; (ZK+2; MACH 2 TTFIND's copy)
        ld      (hl),e
        inc     h
        inc     h
        ld      (hl),d
        inc     h
        inc     h
        ld      a,c
        or      a
        jr      z,.mv
        ld      a,(TTMFR)
        inc     a
        jr      z,.keep                 ; the same position, no move: keep its move
.mv:    ld      a,(TTMFR)
        ld      (hl),a
        inc     h
        inc     h
        ld      a,(TTMTR)
        ld      (hl),a
        jr      .sc
.keep:  inc     h
        inc     h
.sc:    inc     h
        inc     h
        pop     de
        ld      (hl),e
        inc     h
        inc     h
        ld      (hl),d
        inc     h
        inc     h
        ld      (hl),b
        RAMBACK                         ; (MACH 2: the engine's RAM back; H, L kept for the harness's check)
        TSTKOUT
TTSTOX: ret                             ; (the test harness's table check stops here: H = the depth page)

;------------------------------------------------------------------------------
;------------------------------------------------------------------------------
; TTSTAGE (FSTG + FTT) - the table's move as a stage of its own
;
; At the start of a full-width node, when TTMF is an own piece's pseudo-legal
; move (validated by generating that piece's moves, GENONE), it becomes the
; node's only entry (order score 0FFh), TTSF/TTST[PLY] remember it, and INCHK
; bits 5 and 6 owe the capture and the quiet stage. A cut-off on the table's
; move then costs no generation at all.
;   Out:      NZ: the TT stage is set up (go to SRLOOP); Z: none (the capture
;             stage now).
;   Clobbers: AF, BC, DE, HL.
;------------------------------------------------------------------------------
TTSTAGE:
        ld      a,(PLY)
        add     a,80h
        ld      l,a
        ld      h,TTPLYH
        ld      (hl),0FFh               ; TTSF[PLY]: none
        ld      a,(TTMF)
        cp      0FFh
        jr      z,.none
        ld      l,a
        ld      h,BRDH
        ld      a,(hl)                  ; an own piece on 'from'?
        or      a
        jr      z,.none
        and     8
        ld      b,a
        ld      a,(STM)
        cp      b
        jr      nz,.none
        inc     h
        ld      c,(hl)                  ; C = its slot
        ld      hl,(MVPUT)
        ld      (MVCUR),hl
        call    GENONE
        ld      hl,(MVCUR)              ; the first entry with TTMF -> TTMT
        ld      de,(MVPUT)
        ld      a,(TTMF)
        ld      c,a
        ld      a,(TTMT)
        ld      b,a
        call    FINDMV                  ; (the shared list search)
        jr      nz,.drop                ; not there: no TT stage
        inc     l
        inc     l
        ld      a,(hl)                  ; its flag
        ld      hl,(MVCUR)              ; the only entry: from, to, flag, 0FFh
        ld      (hl),c
        inc     l
        ld      (hl),b
        inc     l
        ld      (hl),a
        inc     l
        ld      (hl),0FFh
        inc     hl
        ld      (MVPUT),hl
        ld      (MVHI),hl
        ld      a,(PLY)
        add     a,80h
        ld      l,a
        ld      h,TTPLYH
        ld      (hl),c                  ; TTSF, TTST
        add     a,40h
        ld      l,a
        ld      (hl),b
        ld      hl,INCHK                ; the capture and the quiet stage owed
        ld      a,(hl)
        or      60h
        ld      (hl),a
        xor     a
        ld      (LEGAL),a
        inc     a                       ; NZ
        ret
.drop:  ld      hl,(MVCUR)              ; the one-piece list is dropped
        ld      (MVPUT),hl
.none:  xor     a                       ; Z
        ret

;------------------------------------------------------------------------------
; TTDROP - remove the move tried in the TT stage from MVCUR..MVHI
;
; TTSF/TTST[PLY]; flag AND 7 = 0 or 7, so under-promotions stay. The last
; entry takes its place, MVHI = MVPUT - 4. Clobbers AF, BC, DE, HL.
;------------------------------------------------------------------------------
TTDROP: ld      a,(PLY)
        add     a,80h
        ld      l,a
        ld      h,TTPLYH
        ld      c,(hl)                  ; C = from
        ld      a,c
        cp      0FFh
        ret     z
        ld      a,l
        add     a,40h
        ld      l,a
        ld      b,(hl)                  ; B = to
        ld      hl,(MVCUR)
        ld      de,(MVHI)
.d1:    ld      a,l
        cp      e
        jr      nz,.d2
        ld      a,h
        cp      d
        ret     z
.d2:    ld      a,(hl)
        cp      c
        jr      nz,.d4
        inc     l
        ld      a,(hl)
        cp      b
        jr      nz,.d3
        inc     l
        ld      a,(hl)
        dec     l
        dec     l
        and     7
        jr      z,.d5
        cp      7
        jr      z,.d5
        jr      .d4
.d3:    dec     l
.d4:    inc     hl
        inc     hl
        inc     hl
        inc     hl
        jr      .d1
.d5:    ex      de,hl                   ; MVHI -= 4; the last entry over this one
        dec     hl
        dec     hl
        dec     hl
        dec     hl
        ld      (MVHI),hl
        ld      (MVPUT),hl
        ldi
        ldi
        ldi
        ldi
        ret

;------------------------------------------------------------------------------
; FINDMV (2026.2's size pass): the first 4-byte move entry from HL (below DE)
; whose from and to are C and B. Z and HL = the entry; NZ if none (HL = DE).
; Clobbers A. (TTSTAGE, PVWALK, BOOK.)
;------------------------------------------------------------------------------
FINDMV: ld      a,l
        cp      e
        jr      nz,.f1
        ld      a,h
        cp      d
        jr      z,.no
.f1:    ld      a,(hl)
        cp      c
        jr      nz,.f2
        inc     l
        ld      a,(hl)
        dec     l
        cp      b
        ret     z
.f2:    inc     hl
        inc     hl
        inc     hl
        inc     hl
        jr      FINDMV
.no:    or      a                       ; A = H = D, a move-stack page (non-zero): NZ
        ret
