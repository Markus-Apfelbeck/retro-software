;==============================================================================
; netev.asm - the network's value in the search (FNET 2; the routine that computes it is xnet.asm, in a mapper segment)
;
; Lazy evaluation on the parent's value. A node seldom needs its evaluation itself, only whether it lies above or below a bound. The value of a
; position is close to its parent's with the man that the move took, so that value is handed on, and the network is asked only when it lies within
; NMARG centipawns of a bound the caller compares with. After a promotion the network is always asked.
;
; The marks. Level L is the board after the L-th move made since the root (a null move makes no record and keeps the level); its record is at
; UNDO0 + 16 L (makemove.asm). MAKE writes 14 of its 16 bytes, and the free bits of the squares there come out clear, so a new
; position starts with no mark set and MAKE has nothing to do for it:
;   +0Ah from   bit 3: the value stands at +0Eh (White's view, a word), bit 7: the level's sums stand in the network's segment
;   +0Bh to     bit 3: that value is the network's
; Level 0 has both, with its value in NROOT.
;
;   EVALQ   stand pat: ALPHA and BETA count
;   EVALC   a child before its search (PLY not yet raised): the same bounds from the other side
;   EVALD   DEPTH 1 to 3: BETA + 100 DEPTH (reverse futility), then ALPHA - 150 at DEPTH 1 (futility), else BETA (null move)
;   EVALN   DEPTH 4 up: BETA (null move)
;   EVAL    the value itself
;   In, out, clobbers: EVAL's; the second register set too, when the network is asked.
;==============================================================================
        IFNDEF  NMARG
        DEFINE  NMARG 75
        ENDIF
        IFNDEF  FBKR
        DEFINE  FBKR 0                  ; 1: a king alone against mating material is not the network's (NBARE)
        ENDIF
NETV    EQU     8000h
NETI    EQU     8003h
NETR    EQU     8006h
NETBRD  EQU     9F80h
RFROM   EQU     0Ah                     ; in a record
        ASSERT  MACH = 0 && FUN0 && !FUST && UNDLEN = 10 && MFROM = CASTL + RFROM && MCAP = CASTL + 7 && (UNDO & 0FFFh) = 0

EVALQ:  call    NLAZY
        jp      c,NASK
        call    NOWN
NWIN:   ld      bc,(ALPHA)              ; HL = the value: ALPHA - NMARG .. BETA + NMARG asks
        or      a
        sbc     hl,bc
        ld      bc,NMARG
        add     hl,bc
        push    hl
        ld      hl,(BETA)
        ld      bc,(ALPHA)
        or      a
        sbc     hl,bc
        ld      bc,2 * NMARG
        add     hl,bc
        pop     bc
        or      a
        sbc     hl,bc
        jr      nc,NASK
        jp      EVNET
EVALC:  call    NLAZY
        jp      c,NASK
        call    NOTHER
        jr      NWIN
EVALN:  call    NLAZY
        jr      c,NASK
        call    NOWN
NBETA:  ld      bc,(BETA)
        call    NEAR
        jp      nc,EVNET
        jr      NASK
EVALD:  call    NLAZY
        jr      c,NASK
        call    NOWN
        push    hl
        ld      a,(DEPTH)
        ld      b,a
        push    de
        ld      de,-100
.d1:    add     hl,de
        djnz    .d1
        pop     de
        ld      bc,(BETA)
        call    NEAR
        pop     hl
        jr      c,NASK
        ld      a,(DEPTH)
        dec     a
        jr      z,.d2
        ld      a,(MFLAG)               ; behind a null move no other follows
        cp      0C0h
        jp      z,EVNET
        jr      NBETA
.d2:    ld      bc,150
        add     hl,bc
        ld      bc,(ALPHA)
        call    NEAR
        jp      nc,EVNET
        jr      NASK
EVAL:   call    NLAZY

; NASK: the network's value of the level at UNDOP. The plies before it whose sums do not stand yet are made with it; its own are not kept.
NASK:   ld      hl,(UNDOP)
        ld      a,l
        or      RFROM
        ld      l,a
        push    hl
        ld      b,0                     ; B = the plies that wait
        bit     7,(hl)
        jr      nz,.n1
        inc     b
.n0:    ld      a,l
        sub     10h
        ld      l,a
        jr      nc,$ + 3
        dec     h
        bit     4,h
        jr      z,.n1                   ; level 0
        bit     7,(hl)
        jr      nz,.n1
        set     7,(hl)
        inc     b
        jr      .n0
.n1:    pop     hl
        push    hl
        ld      a,h                     ; C = the level
        rrca
        rrca
        rrca
        rrca
        and     0F0h
        ld      c,a
        ld      a,l
        rrca
        rrca
        rrca
        rrca
        and     0Fh
        or      c
        inc     a
        ld      c,a
        call    NCALL
        pop     hl
        set     3,(hl)
        inc     l
        set     3,(hl)
        inc     l
        inc     l
        inc     l
        ld      (hl),e
        inc     l
        ld      (hl),d
        jp      EVNET

; NCALL: DE = the network's value, White's view, in centipawns; B plies wait, C = the level
NCALL:  ld      a,0                     ; (NDATA) the routine's segment
        out     (0FEh),a
        ld      a,b
        call    NETV
        ld      d,h                     ; x 19 / 4: Xaver's centipawns
        ld      e,l
        add     hl,hl
        add     hl,de
        sra     h
        rr      l
        sra     h
        rr      l
        ex      de,hl
        add     hl,hl
        add     hl,hl
        add     hl,de
        ex      de,hl
        ret

; NLAZY: DE = the value handed on, White's view; CY: the network must be asked. Does not come back when nothing is left to do: at a dead draw
; (FDEAD) and where the network's value stands already.
NLAZY:  ld      a,(PHASE)
        cp      3
        jr      c,.few
.live:
        IF FBKR
        cp      13                      ; one side without a man: the other has 12 at most, but for men won by promotion
        call    c,NBARE
        ENDIF
        ld      hl,(UNDOP)
        bit     4,h
        jr      z,.root
        ld      a,l
        or      RFROM
        ld      l,a
        bit     3,(hl)
        jr      z,.walk
        inc     l
        ld      c,(hl)
        inc     l
        inc     l
        inc     l
        ld      e,(hl)
        inc     l
        ld      d,(hl)
        ld      a,c
        and     8
        ret     z                       ; (NC)
.known: pop     hl
        jp      EVNET
.root:  ld      de,(NROOT)
        jr      .known
.few:   ld      c,a                     ; FDEAD's rule (makemove.asm)
        ld      a,(EPCN+1)
        ld      b,a
        ld      a,(EPCN+9)
        or      b
        ld      a,c
        jr      nz,.live
        cp      2
        jr      c,.dead
        ld      a,(EPCN+2)
        ld      b,a
        ld      a,(EPCN+10)
        or      b
        cp      2
        ld      a,c
        jr      nz,.live
.dead:  pop     hl
        ld      hl,8000h
        ret
.walk:  push    hl
        ld      de,0                    ; DE = what the moves have taken since the last value
.w1:    inc     l
        inc     l
        ld      a,(hl)                  ; the flag: en passant, a promotion?
        and     87h
        jr      nz,.odd
        ld      a,l
        sub     5
        ld      l,a
        ld      a,(hl)                  ; the man taken
.w2:    or      a
        jr      z,.w3
        add     a,a
        add     a,LOW NWORTH
        ld      c,a
        ld      b,HIGH NWORTH
        ld      a,(bc)
        add     a,e
        ld      e,a
        inc     c
        ld      a,(bc)
        adc     a,d
        ld      d,a
.w3:    ld      a,l
        and     0F0h
        sub     10h - RFROM
        ld      l,a
        jr      nc,$ + 3
        dec     h
        bit     4,h
        jr      z,.w4
        bit     3,(hl)
        jr      z,.w1
        inc     l
        inc     l
        inc     l
        inc     l
        jr      .w5
.w4:    ld      hl,NROOT
.w5:    ld      a,(hl)
        add     a,e
        ld      e,a
        inc     hl
        ld      a,(hl)
        adc     a,d
        ld      d,a
        pop     hl
        set     3,(hl)
        inc     l
        inc     l
        inc     l
        inc     l
        ld      (hl),e
        inc     l
        ld      (hl),d
        or      a
        ret
.odd:   rlca
        jr      nc,.promo
        inc     l
        ld      a,(hl)                  ; a pawn of the other colour
        xor     8
        jr      .w2
.promo: pop     hl
        scf
        ret

        IF FBKR
; NBARE: a king alone against a rook, a queen, two bishops, or bishop and knight (MUCAN): the network, trained on games that end before, does not find
; the mates. The value is 1,024 (so that the last man taken pays), the men and the mop-up's bonus; it is the level's from now on, and the
; caller of the evaluation gets it without the mop-up a second time. Comes back if the board is another. Clobbers all but IX, IY.
NBARE:  ld      hl,EPCN + 1
        call    .men
        ld      c,8                     ; C = the strong side
        jr      z,.weak
        ld      l,LOW EPCN + 9
        call    .men
        ret     nz
        ld      c,a
.weak:  ld      a,LOW EPCN
        add     a,c
        ld      l,a
        call    MUCAN
        ret     nc
        ld      de,1024
        ld      b,7
.m1:    ld      a,LOW EPCN
        add     a,c
        add     a,b
        ld      l,a
        ld      h,EPCNH
        ld      a,(hl)
        or      a
        jr      z,.m3
        push    bc
        ld      c,a
        ld      a,b
        add     a,a
        add     a,LOW (NWORTH + 16)
        ld      l,a
        ld      h,HIGH NWORTH
        ld      a,(hl)
        inc     l
        ld      h,(hl)
        ld      l,a
        ex      de,hl
.m2:    add     hl,de
        dec     c
        jr      nz,.m2
        ex      de,hl
        pop     bc
.m3:    djnz    .m1
        ld      a,(PLIST)
        ld      b,a
        ld      a,(PLIST + 16)
        ld      l,a
        ld      a,c
        push    af
        or      a
        ld      a,l
        jr      z,.k1                   ; A = the lone king, B = the other
        ld      a,b
        ld      b,l
.k1:    call    MUBON
        add     a,e
        ld      e,a
        jr      nc,$ + 3
        inc     d
        pop     af
        or      a
        jr      z,.k2
        xor     a
        sub     e
        ld      e,a
        sbc     a,a
        sub     d
        ld      d,a
.k2:    ld      hl,(UNDOP)
        bit     4,h
        jr      z,.k3
        ld      a,l
        or      RFROM
        ld      l,a
        set     3,(hl)
        inc     l
        set     3,(hl)
        inc     l
        inc     l
        inc     l
        ld      (hl),e
        inc     l
        ld      (hl),d
        jr      .k4
.k3:    ld      (NROOT),de
.k4:    pop     hl
        pop     hl
        jp      EVHM
.men:   ld      a,(hl)                  ; A = 0, Z: no man but the king; L = a side's pawns
        inc     l
        or      (hl)
        inc     l
        inc     l
        inc     l
        or      (hl)
        inc     l
        or      (hl)
        inc     l
        or      (hl)
        ret
        ENDIF

; NOWN, NOTHER: HL = the value DE for the side to move, for the other, biased by 8000h. Clobber A.
NOTHER: ld      a,(STM)
        xor     8
        jr      NOWN.n1
NOWN:   ld      a,(STM)
        or      a
.n1:    ld      hl,8000h
        jr      nz,.n2
        add     hl,de
        ret
.n2:    or      a
        sbc     hl,de
        ret
; NEAR: CY: HL lies within NMARG of BC. Clobbers A, BC, HL.
NEAR:   or      a
        sbc     hl,bc
        ld      bc,NMARG
        add     hl,bc
        ld      a,h
        or      a
        ret     nz
        ld      a,l
        cp      2 * NMARG + 1
        ret

; NSTART: level 0, before the first iteration: its sums from the board, its value
NSTART: ld      a,(NCALL + 1)
        out     (0FEh),a
        ld      hl,BRDH << 8
        ld      de,NETBRD
        ld      bc,80h
        ldir
        call    NETR
        ld      bc,0
        call    NCALL
        ld      (NROOT),de
        ret
NROOT:  DW      0

; NDATA: ENG_DATA for the network's files (api.asm): A = the file - 1, 4 and 5 the rows, 6 the routine; B = 0 ask, 1 loaded
NDATA:  sub     4
        ret     c                       ; id 4: the table sets are not this engine's
        cp      3
        ccf
        ret     c
        ld      e,c                     ; E = page 1's segment
        ld      c,a
        call    SEGIX
        ret     c
        ld      hl,NETV
        dec     b
        ret     nz                      ; (NC)
        bit     1,c
        ret     z
        ld      (NCALL + 1),a
        ld      b,a
        ld      c,0
        call    SEGIX
        push    af
        inc     c
        call    SEGIX
        ld      d,a
        ld      a,b
        di
        out     (0FEh),a
        pop     af
        call    NETI
        call    UIMAP0
        or      a
        ret
; what a move gains for White that takes the man, by his code, centipawns
        IF LOW $ > 0E0h
        ALIGN   256
        ENDIF
NWORTH: DW      0,-100,-300,0,0,-320,-500,-950, 0,100,300,0,0,320,500,950
        ASSERT  2 * NMARG < 255
