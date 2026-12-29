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
; bytes 2 and 3. Scores are biased by 8000h; mate scores (below MATED or from
; MATING) are stored relative to the node (score -/+ PLY) and turned back on a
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
        IF FTTS
TTCLR:  ld      hl,TTB                  ; the seven pages (N48Y: planes)
        ld      de,TTB+1
        ld      bc,(7 << (8 - N48Y)) - 1
        ld      (hl),0
        ldir
        ret
        ELSE
        IF FTT2
TTCLR:  ld      hl,TTB                  ; both tables empty: 5B00h-68FFh, the depth pages of the second, its 24 halves of a page
        ld      de,TTB+1
        ld      bc,14 * 256 - 1
        ld      (hl),0
        ldir
        ld      hl,TT2D
        ld      de,TT2D+1
        ld      b,2                     ; (BC = 512: one byte more than needed, F800h, is free too)
        ld      (hl),0
        ldir
        ld      h,VTH
.c1:    ld      a,h
        and     3
        jr      z,.c3                   ; codes 0, 4, 8, 12: no piece, nothing freed
        ld      l,80h
.c2:    ld      (hl),0
        inc     l
        jr      nz,.c2
.c3:    ld      a,h                     ; page E0h + code, then B0h + code
        xor     VTH ^ ZB2H
        ld      h,a
        cp      VTH
        jr      c,.c1
        inc     a
        ld      h,a
        cp      VTH + 16
        jr      nz,.c1
        ret
        ELSE
        IF FTT2T
TTCLR:  ld      hl,TTB                  ; the test build: all planes of both halves, as the 48K clears its own
        ld      de,TTB+1
        ld      bc,1E00h - 1
        ld      (hl),0
        ldir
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
        ENDIF
        ENDIF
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
        IF FTTS
; FTTS: plane f at page TTBH + f, L = the lower 7 bits of key byte 0, bit 7 the slot. Out as below, with H = TTBH and L the slot's; no TTHB.
; N48Y: L = the lower 6 bits, bit 6 (TTSL) the slot; the planes 0 to 3 as before, 4 to 6 (the score, the depth) in the upper halves from TTBH on.
        IF N48Y
TTSL    EQU     6
TTDPG   EQU     TTBH + 2                ; the depths' page
        ELSE
TTSL    EQU     7
TTDPG   EQU     TTBH + 6
        ENDIF
TTFIND: ld      hl,(ZK)
        res     TTSL,l
        IF N48Y
        res     7,l
        ENDIF
        ld      h,TTBH
        ld      de,(ZK+2)               ; E = key byte 2, D = key byte 3
        ld      a,e
        cp      (hl)
        JRF      nz,.f1
        inc     h
        ld      a,d
        cp      (hl)
        jr      nz,.f0
        dec     h
        scf                             ; slot 0
        ret
.f0:    dec     h
.f1:    set     TTSL,l
        ld      a,e
        cp      (hl)
        JRF      nz,.miss
        inc     h
        ld      a,d
        cp      (hl)
        jr      nz,.miss
        dec     h
        scf                             ; slot 1
        ret
.miss:  or      a
        ret
        ELSE
        IF FTT2
; FTT2: 1,024 entries on the 48K, key byte 1's bit 4 the table. Six planes of a slot lie at pages P, P + 1, P + 2, P + 4, P + 5,
; P + 6 in both tables, the depth apart (TTDP):
;   table 1 (5B00h-68FFh): slot 0 at P = 5Bh, slot 1 at 62h, L = key byte 0, the depth in the gap, P + 3.
;   table 2: the upper halves that FKEY1 left free. Slot 0 at P = E1h (buckets 0-7Fh) or E9h (80h-FFh), slot 1 at B1h or B9h,
;            L = the bucket OR 80h; the depths at TT2D (slot 0) and TT2D + 100h, L = the bucket.
; Out as TTFIND's: carry and H = the slot's first page, or no carry. TTHB = slot 0's.
TTFIND: ld      hl,(ZK)
        bit     4,h
        ld      h,TTBH
        jr      z,.t
        ld      h,VTH + 1
        bit     7,l
        jr      z,.t0
        ld      h,VTH + 9
.t0:    set     7,l
.t:     ld      a,h
        ld      (TTHB),a
        ld      de,(ZK+2)
        ld      a,e
        cp      (hl)
        jr      nz,.f1
        inc     h
        ld      a,d
        cp      (hl)
        jr      nz,.f0
        dec     h
        scf
        ret
.f0:    dec     h
.f1:    call    TTS1
        ld      a,e
        cp      (hl)
        jr      nz,.miss
        inc     h
        ld      a,d
        cp      (hl)
        jr      nz,.miss
        dec     h
        scf
        ret
.miss:  or      a
        ret
; TTS1: H from slot 0's page to slot 1's. Clobbers AF.
TTS1:   ld      a,7
        bit     7,h
        jr      z,.a
        ld      a,LOW (ZB2H - VTH)
.a:     add     a,h
        ld      h,a
        ret
; TTDP: from a slot's last plane (P + 6), HL = its depth byte. Clobbers F (table 1: AF).
TTDP:   bit     7,h
        jr      nz,.d2
        dec     h
        dec     h
        dec     h
        ret
.d2:    bit     3,h                     ; E9h-EFh, B9h-BFh: the buckets from 80h on
        jr      nz,.d3
        res     7,l
.d3:    bit     6,h                     ; E1h ..: slot 0
        ld      h,HIGH TT2D
        ret     nz
        inc     h
        ret
        ASSERT  (VTH & 4Fh) == 40h && (ZB2H & 4Fh) == 0 && (TT2D & 0FFh) == 0
        ELSE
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
        ENDIF
        ENDIF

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
        IF FTT2
        inc     h
        inc     h
        ld      a,(hl)
        ld      (TTMF),a
        inc     h
        inc     h
        ld      a,(hl)
        ld      (TTMT),a
        inc     h
        ld      e,(hl)
        inc     h
        ld      d,(hl)
        call    TTDP
        ld      a,(hl)
        ld      (TTD),a
        ELSE
        ld      a,h                     ; the slot's move, score and depth byte
        add     a,4 - 2 * FTTS
        ld      h,a
        ld      a,(hl)
        ld      (TTMF),a
        TTNEXT
        ld      a,(hl)
        ld      (TTMT),a
        TTSCOR
        ld      e,(hl)
        TTNEXT
        ld      d,(hl)                  ; DE = the stored score
        TTNEXT
        ld      a,(hl)
        ld      (TTD),a
        ENDIF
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
        IF FTUN
        jr      z,.miss
        ELSE
        jp      z,.miss
        ENDIF
.nd:    ex      de,hl                   ; HL = the stored score; mate scores
        ld      bc,MATED                ; back to the root's count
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
.m1:    ld      bc,MATING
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
        IF FTUN
        jr      z,.miss
        ELSE
        jp      z,.miss
        ENDIF
        cp      40h
        jr      z,.low
        jr      c,.up
        IF TTFW = 2
        ld      de,(ALPHA)              ; (TTFW 2) bounds at any window, an exact entry only at a
        inc     de                      ; null window (BETA = ALPHA + 1); CalcSim Chess C64 tests the window
        ld      a,(BETA)                ; before the draw and mate steps, which have no side
        cp      e                       ; effect: the same misses
        IF FTUN
        jr      nz,.miss
        ELSE
        jp      nz,.miss
        ENDIF
        ld      a,(BETA+1)
        cp      d
        IF FTUN
        jr      nz,.miss
        ELSE
        jp      nz,.miss
        ENDIF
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
        IF FTUN
        jr      c,.miss
        ELSE
        jp      c,.miss
        ENDIF
.rb:    ld      hl,(BETA)
        scf
        ret
.up:    ld      de,(ALPHA)              ; upper bound <= ALPHA: ALPHA
        ld      a,e
        sub     l
        ld      a,d
        sbc     a,h
        IF FTUN
        jr      c,.miss
        ELSE
        jp      c,.miss
        ENDIF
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
        JRF      c,.s0
        ld      a,31
.s0:    or      b
        ld      b,a                     ; B = the depth byte
        ld      de,MATED                ; mate scores relative to this node
        or      a
        sbc     hl,de
        add     hl,de
        JRF      nc,.s1
        ld      a,(PLY)
        ld      e,a
        ld      d,0
        or      a
        sbc     hl,de
        jr      .s2
.s1:    ld      de,MATING
        or      a
        sbc     hl,de
        add     hl,de
        JRF      c,.s2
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
        IF FTT2
        ld      a,(TTHB)
        ld      d,a                     ; D = slot 0's first page, E = L there
        ld      e,l
        add     a,6
        ld      h,a
        call    TTDP
        ld      a,(hl)
        ex      de,hl
        ELSE
        IF FTTS
        res     TTSL,l                  ; slot 0's depth byte
        IF N48Y
        set     7,l
        ENDIF
        ld      h,TTDPG
        ELSE
        ld      a,(TTHB)                ; slot 0's depth byte (page B + 12)
        add     a,12
        ld      h,a
        ENDIF
        ld      a,(hl)
        ENDIF
        IF FTT2
        ld      e,a
        xor     b
        jp      m,.w                    ; the other age: slot 0
        ld      a,e
        and     1Fh
        ld      e,a
        ld      a,(DEPTH)
        cp      e
        jr      nc,.bump                ; not deeper there: slot 0, its entry to slot 1 first
        call    TTS1
        jr      .w
        ASSERT  TTBUMP
.bump:  ld      d,h                     ; plane by plane from slot 0 to slot 1 (D), the depth last
        call    TTS1
        ld      e,h                     ; E = slot 1's page, D = slot 0's
        ld      a,6                     ; planes left
.b1:    ex      af,af'
        ld      h,d
        ld      a,(hl)
        ld      h,e
        ld      (hl),a
        inc     d
        inc     e
        ex      af,af'
        cp      4                       ; the gap after the third plane
        jr      nz,.b2
        inc     d
        inc     e
.b2:    dec     a
        jr      nz,.b1
        dec     d                       ; the last planes, P + 6
        dec     e
        push    hl
        ld      h,d
        call    TTDP
        ld      a,(hl)
        ex      af,af'
        pop     hl
        push    hl
        ld      h,e
        call    TTDP
        ex      af,af'
        ld      (hl),a
        pop     hl
        ld      a,(TTHB)
        ld      h,a
        jr      .w
.same:  inc     c
.w:     ld      de,(ZK+2)
        ld      (hl),e
        inc     h
        ld      (hl),d
        inc     h
        ld      a,c
        or      a
        ld      a,(TTMF)
        jr      z,.mv
        inc     a
        jr      z,.keep                 ; the same position, no move: keep its move
        dec     a
.mv:    ld      (hl),a
        inc     h
        inc     h
        ld      a,(TTMT)
        ld      (hl),a
        jr      .sc
.keep:  inc     h
        inc     h
.sc:    inc     h
        pop     de
        ld      (hl),e
        inc     h
        ld      (hl),d
        call    TTDP
        ld      (hl),b
        ret
        ELSE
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
        IF FTTS
        set     TTSL,l                  ; slot 1
        jr      .w1
        ELSE
        ld      a,(TTHB)                ; slot 1
        inc     a
        ld      h,a
        jr      .w
        ENDIF
        IF TTBUMP
; (TTBUMP, LEO IV; CalcSim Chess C64's TSBMP) slot 0 (same age, not deeper) is replaced by another position: its
; seven planes move to slot 1 first (plane f of slot 1 is one page above slot 0's). An empty slot 0 of the same
; age is copied too, as CalcSim Chess C64 does. L = the bucket.
        IF FTTS
        IF N48Y
.bump:  ld      h,TTBH + 3              ; both halves of a page, from the fourth page's lower one down
        res     7,l
.b1:    ld      a,(hl)
        set     TTSL,l
        ld      (hl),a
        res     TTSL,l
        ld      a,l
        xor     80h
        ld      l,a
        jp      p,.b1
        dec     h
        ld      a,h
        cp      TTBH
        jr      nc,.b1
        ELSE
.bump:  ld      a,(hl)                  ; from the depth's plane down
        set     TTSL,l
        ld      (hl),a
        res     TTSL,l
        dec     h
        ld      a,h
        cp      TTBH
        JRF      nc,.bump
        ENDIF
        ELSE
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
        ENDIF
        IF FTTS
.w0:
.w1:    ld      h,TTBH
        IF N48Y
        res     7,l
        ENDIF
        ELSE
.w0:    ld      a,(TTHB)                ; slot 0
        ld      h,a
        ENDIF
        jr      .w
.same:  inc     c
.w:     ld      de,(ZKR)                ; (ZK+2; MACH 2 TTFIND's copy)
        ld      (hl),e
        TTNEXT
        ld      (hl),d
        TTNEXT
        ld      a,c
        or      a
        jr      z,.mv
        ld      a,(TTMFR)
        inc     a
        jr      z,.keep                 ; the same position, no move: keep its move
.mv:    ld      a,(TTMFR)
        ld      (hl),a
        TTNEXT
        ld      a,(TTMTR)
        ld      (hl),a
        JRF      .sc
.keep:  TTNEXT
.sc:    TTSCOR
        pop     de
        ld      (hl),e
        TTNEXT
        ld      (hl),d
        TTNEXT
        ld      (hl),b
        ENDIF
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
        ld      (hl),0FFh - (FPKM != 0) ; (FPKM: 0FFh is PICKB's mark behind the last entry)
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
        JRF      nz,.f1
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
