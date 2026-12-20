;==============================================================================
; zobrist.asm - the position key and repetition draws in the search
;
; Purpose. A 32-bit key identifies the position for the transposition table,
; the opening book and the repetition test. It is the XOR of a random 32-bit
; number per (piece code, square) for every piece, kings included [1], of the
; castling rights CASTL (entry 0-15), of the e.p. square (entry 16 + (EPSQ AND
; 15); "none", 0CCh, is entry 28) and, with Black to move, of the side
; (entry 32).
;
; The keys are CalcSim Chess C64's, byte for byte: the same generator, seed and drawing
; order (ZINIT), so a key here equals the 6510 engine's key of the same
; position. Only the storage differs (vars.asm). That choice made the book and
; the transposition table testable against the 6510 engine, and an
; independent Python model of the 6510 key reproduced the key of all 90 test
; positions (10 Dec 2026).
;
; MAKE updates ZK incrementally (makemove.asm, phase C) and the undo record
; restores it. REPS: at every search node with HMC >= 4, a position equal to
; one 4, 6, ... plies back (as far as HMC reaches; the path, then the game) is
; a draw: the node returns 8000h. In CalcSim Chess C64's self-play this feature won
; +28.2 Elo.
;
; The incremental check. A harness command plays random legal walks and
; compares the incremental ZK and SCORE with CALCSC's from scratch after every
; move: 10,074 random moves, 0 differences. On its first run it found two
; defects in MAKE (10 Dec 2026): the castling key code used a scratch cell
; that GENLEG holds across its MAKEs, and the castling rook's score term used
; MPC OR 6, which turns the king into a queen, where (MPC AND 8) OR 6 was
; meant. The search tests had not caught the second: on the test positions
; the wrong rook bonus changed no move, score or node count.
;
; [1] Albert L. Zobrist, "A New Hashing Method with Application for Game
;     Playing", Technical Report 88, Computer Science Department, University
;     of Wisconsin, Madison, 1970; reprinted in ICCA Journal 13(2), 1990.
;==============================================================================

; (the ZT macro, a key term in the alternate registers: macros.asm)

;------------------------------------------------------------------------------
; ZRND - A = the next byte of CalcSim Chess C64's key generator
;
; An 8-bit form of Marsaglia's xorshift [1] on four bytes x, y, z, w (ZK ..
; ZK+3 during ZINIT), output w + y: t = x ^ (x << 3), t ^= t >> 2; x = y,
; y = z, z = w; w ^= (w >> 5) ^ t. Tiny, and reproducible on a 6510 and a Z80
; alike, which is all a key generator for this purpose has to be.
;   Clobbers: AF, BC.
;
; [1] George Marsaglia, "Xorshift RNGs", Journal of Statistical Software
;     8(14), 2003.
;------------------------------------------------------------------------------
ZRND:   ld      a,(ZK)                  ; t = x ^ (x << 3)
        ld      b,a
        add     a,a
        add     a,a
        add     a,a
        xor     b
        ld      b,a
        srl     a                       ; t ^= t >> 2
        srl     a
        xor     b
        ld      b,a                     ; B = t
        ld      a,(ZK+1)                ; x = y, y = z, z = w
        ld      (ZK),a
        ld      a,(ZK+2)
        ld      (ZK+1),a
        ld      a,(ZK+3)
        ld      (ZK+2),a
        ld      c,a                     ; w ^= (w >> 5) ^ t
        srl     a
        srl     a
        srl     a
        srl     a
        srl     a
        xor     c
        xor     b
        ld      (ZK+3),a
        ld      c,a
        ld      a,(ZK+1)                ; out: w + y
        add     a,c
        ret

;------------------------------------------------------------------------------
; ZINIT - the key tables from the fixed seed (5Ah, C3h, 1Dh, E7h)
;
; The bytes are drawn in CalcSim Chess C64's order: its 16 key pages q = 0-15 (key byte
; q >> 2, code group q AND 3), each indexed by the square with the code's bits
; 0 and 1 folded into index bits 3 and 7; then its ZCE block (4 planes of 64
; entries). Each byte is stored at this engine's place for it; bytes of no
; piece code are drawn and dropped. Runs after VTINIT, CRM and ATKINI, because
; it writes into the upper halves of their pages.
;   Clobbers: AF, BC, DE, HL, AF'.
;   Cycles:   cold; most of ENG_INIT's 2.74 million T-states.
;------------------------------------------------------------------------------
ZINIT:  ld      hl,5AC3h
        ld      a,h
        ld      (ZK),a
        ld      a,l
        ld      (ZK+1),a
        ld      a,1Dh
        ld      (ZK+2),a
        ld      a,0E7h
        ld      (ZK+3),a
        ld      d,0                     ; D = q (the 6510 page), E = the index
.page:  ld      e,0
.byte:  call    ZRND
        ex      af,af'                  ; A' = the byte
        ld      a,e                     ; the code: (q AND 3) x 4 + idx bit 3 + idx bit 7 x 2
        and     8
        rrca
        rrca
        rrca
        ld      c,a
        bit     7,e
        jr      z,.b1
        set     1,c
.b1:    ld      a,d
        and     3
        add     a,a
        add     a,a
        or      c                       ; A = the piece code
        ld      c,a
        and     3
        jr      z,.skip                 ; codes 0, 4, 8, 12: no piece
        ld      a,d                     ; key byte q >> 2: 0, 1 in the value
        and     0Ch                     ; page, 2, 3 in ZB2
        cp      8
        ld      a,c
        jr      c,.vt
        add     a,ZB2H
        jr      .pg
.vt:    add     a,VTH
.pg:    ld      h,a
        ld      a,e
        and     77h                     ; the square
        or      80h
        bit     2,d                     ; bytes 1 and 3: + 8
        jr      z,.lo
        or      8
.lo:    ld      l,a
        ex      af,af'
        ld      (hl),a
        jr      .next
.skip:  ex      af,af'
.next:  inc     e
        jr      nz,.byte
        inc     d
        ld      a,d
        cp      16
        jr      nz,.page
.zce:   call    ZRND                    ; ZCE: plane E >> 6, entry E AND 63
        ld      c,a
        ld      a,e
        and     63
        cp      33
        jr      nc,.zn                  ; entries 33-63: drawn and dropped
        add     a,a
        add     a,a
        ld      l,a
        ld      a,e
        rlca
        rlca
        and     3
        or      l
        ld      l,a
        ld      h,ZB2H
        ld      (hl),c
.zn:    inc     e
        jr      nz,.zce
        ret

;------------------------------------------------------------------------------
; ZCEX - ZK ^= ZCE4 entry A (castling 0-15, e.p. 16-31, side 32). Clobbers AF, HL.
;------------------------------------------------------------------------------
ZCEX:   add     a,a
        add     a,a
        ld      l,a
        ld      h,ZB2H
        ld      a,(ZK)
        xor     (hl)
        ld      (ZK),a
        inc     l
        ld      a,(ZK+1)
        xor     (hl)
        ld      (ZK+1),a
        inc     l
        ld      a,(ZK+2)
        xor     (hl)
        ld      (ZK+2),a
        inc     l
        ld      a,(ZK+3)
        xor     (hl)
        ld      (ZK+3),a
        ret

;------------------------------------------------------------------------------
; ZFULL - ZK from scratch (CALCSC): every piece, then castling, e.p., side.
; Clobbers AF, C, HL and the alternate BC', DE', HL'.
;------------------------------------------------------------------------------
ZFULL:  exx
        ld      bc,0
        ld      d,b
        ld      e,b
        exx
        ld      c,0                     ; C = the slot
.zf1:   ld      h,PLISTH
        ld      l,c
        ld      a,(hl)
        cp      0CCh
        jr      z,.zf2
        ld      l,a
        ld      h,BRDH
        ld      (ZTMP),hl               ; ZTMP = the square
        ld      a,(hl)                  ; A = the piece
        exx
        ld      hl,(ZTMP)
        ZT
        exx
.zf2:   inc     c
        ld      a,c
        cp      32
        jr      nz,.zf1
        exx
        ld      (ZK),bc
        ld      (ZK+2),de
        exx
        ld      a,(CASTL)
        call    ZCEX
        ld      a,(EPSQ)
        and     15
        or      16
        call    ZCEX
        ld      a,(STM)
        or      a
        ret     z
        ld      a,32
        jp      ZCEX

;------------------------------------------------------------------------------
; REPS - Z if the position repeats one 4, 6, ... plies back
;
; As far as HMC reaches: on the search path (the key saved in the undo record
; of the move made at that ply: UNDOP holds ply PLY - 1, so ply PLY - RI is
; RI - 1 records down), then in the game (ZGK[NPLY - (RI - PLY)], none below
; the game's start). One repetition counts as a draw inside the search, the
; common practice, because a side that can repeat once can repeat again.
;   In:       ZK, PLY, HMC, NPLY, UNDOP.
;   Out:      Z: a repetition; NZ: none.
;   Clobbers: AF, BC, DE, HL.
;------------------------------------------------------------------------------
        IF FUST
REPS:   ld      c,4                     ; C = RI; the keys by PLY (ZKH, stored by MAKE)
.rp1:   ld      a,(PLY)
        sub     c
        jr      c,.game                 ; further back than the root
        add     a,a
        add     a,a
        ld      l,a
        ld      h,HIGH ZKH
        ld      de,ZK
        ld      b,4
.rp2:   ld      a,(de)
        cp      (hl)
        jr      nz,.rp3
        inc     l
        inc     e
        djnz    .rp2
        xor     a                       ; Z: repeated
        ret
.rp3:   inc     c                       ; two plies further back
        inc     c
        ld      a,(HMC)
        cp      c
        jr      nc,.rp1
        ELSE
REPS:   ld      hl,(UNDOP)              ; HL = the record of ply PLY - 3 (RI = 4)
        ld      de,-48
        add     hl,de
        ld      bc,4                    ; C = RI
.rp1:   ld      a,(PLY)
        sub     c
        jr      c,.game                 ; further back than the root
        push    hl
        ld      de,ZK - CASTL           ; the key in the record
        add     hl,de
        ld      de,ZK
        ld      b,4
.rp2:   ld      a,(de)
        cp      (hl)
        jr      nz,.rp3
        inc     l
        inc     e
        djnz    .rp2
        pop     hl
        xor     a                       ; Z: repeated
        ret
.rp3:   pop     hl
        ld      de,-32                  ; two plies further back
        add     hl,de
        inc     c
        inc     c
        ld      a,(HMC)
        cp      c
        jr      nc,.rp1
        ENDIF
.no:    or      1                       ; NZ
        ret
.game:  neg                             ; A = RI - PLY
        ld      e,a
        ld      d,0
        ld      hl,(NPLY)
        or      a
        sbc     hl,de
        jr      c,.no                   ; before the game's start
        IF FUST
        add     hl,hl
        add     hl,hl
        ld      de,ZGK
        add     hl,de
        ELSE
        ld      de,ZGK
        add     hl,de
        ENDIF
        ld      de,ZK
        ld      b,4
.rg1:   ld      a,(de)
        cp      (hl)
        IF FUST
        jr      nz,.rg2
        inc     hl
        ELSE
        jr      nz,.rg2
        inc     h
        inc     h
        ENDIF
        inc     e
        djnz    .rg1
        xor     a
        ret
.rg2:   ld      a,(HMC)                 ; next distance: RI + 2, if HMC reaches it
        inc     c
        inc     c
        cp      c
        jr      c,.no
        ld      a,(PLY)
        sub     c
        jr      .game
