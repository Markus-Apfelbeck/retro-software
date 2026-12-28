;==============================================================================
; netev.asm - the network's value in the search (FNET 2; the routine that computes it is xnet.asm in a mapper segment on the MSX, xnetzx.asm on the
; ZX Spectrum 128K)
;
; Lazy evaluation on the parent's value. A node seldom needs its evaluation itself, only whether it lies above or below a bound. The value of a
; position is close to its parent's with the man that the move took, so that value is handed on, and the network is asked only when it lies within
; NMARG centipawns of a bound the caller compares with. After a promotion the network is always asked.
;
; VAL is that value, White's view + VBIAS. It belongs to the position: MAKE keeps the parent's in the undo record and adds the man taken (NWORTH),
; UNMAKE puts it back, and the network's value takes its place. Bit 14 clear: a value, -8,192 to 8,191; set: ask (VASK, a promotion's).
;
; The marks. Level L is the board after the L-th move made since the root (a null move makes no record and keeps the level); its record is at
; UNDO0 + 16 L (makemove.asm). The free bits of its two squares come out of MAKE clear, so a new position starts with no mark set and
; MAKE has nothing to do for it:
;   from   bit 7: the level's sums stand in the network's memory
;   to     bit 3: VAL is the network's
; Level 0 has both.
;
;   EVALQ   stand pat: ALPHA and BETA count
;   EVALC   a child before its search (PLY not yet raised): the same bounds from the other side
;   EVALD   DEPTH 1 to 3: BETA + 100 DEPTH (reverse futility), then ALPHA - 150 at DEPTH 1 (futility), else BETA (null move)
;   EVALN   DEPTH 4 up: BETA (null move)
;   EVAL    the value itself
;   In, out, clobbers: EVAL's; the second register set too, when the network is asked.
;==============================================================================
        IFNDEF  NMARG
        DEFINE  NMARG 50
        ENDIF
        IFNDEF  NSCAL                   ; the network's scale: 16ths of Xaver's centipawns in one unit of its output tables; every
        DEFINE  NSCAL 76                ; network has its own, fitted on positions with known scores
        ENDIF
NSCALE  EQU     NSCAL                   ; (for the program's tools)
NSCI    EQU     NSCAL / 16
        IF NSCAL & 1                    ; the fraction NSCF / 2^NSCS in its lowest terms
NSCS    EQU     4
        ELSEIF NSCAL & 2
NSCS    EQU     3
        ELSEIF NSCAL & 4
NSCS    EQU     2
        ELSE
NSCS    EQU     1
        ENDIF
NSCF    EQU     (NSCAL & 15) >> (4 - NSCS)
        IFNDEF  FSWT
        DEFINE  FSWT 0                  ; 1: scale 41 or 28 in one form of code, so that the program can change scale and margin with the level: the bytes
        ENDIF                           ; that differ between the two builds (tools/switch.py lists them) are written over, no clock but a NOP's is lost
        IFNDEF  FBKR
        DEFINE  FBKR 0                  ; 1: a king alone against mating material is not the network's (NBARE)
        ENDIF
        IF MACH = 0
NETV    EQU     8000h
NETI    EQU     8003h
NETR    EQU     8006h
NETV1   EQU     8009h                   ; one ply waits, HL = its record
NETBRD  EQU     9F80h
        ELSE
NETV    EQU     NX.NETV
NETV1   EQU     NX.NETV1
        ENDIF
RFROM   EQU     MFROM - CASTL           ; in a record
VBIAS   EQU     2000h
VASK    EQU     6000h
        ASSERT  NSCI = 1 || NSCI = 2 || NSCI = 4
        ASSERT  (MACH = 0 || MACH = 2) && FUN0 && !FUST && UNDLEN = 12 && MCAP = CASTL + 7 && (UNDO & 0FFFh) = 0

; VALUE: DE = VAL, on to NASK when the network must be asked; few men are looked at first (NFEW, which may answer itself)
        MACRO   VALUE
        ld      a,(PHASE)
        cp      3 + 10 * FBKR           ; one side without a man: the other has 12 at most, but for men won by promotion
        call    c,NFEW
        ld      de,(VAL)
        bit     6,d
        jp      nz,NASK
        ENDM

        MACRO   NEVQ
EVALC:  VALUE
        ld      a,(STM)
        or      a
        jr      z,NBLK
NWHT:   ld      hl,8000h - VBIAS        ; HL = the value for the side whose bounds count, biased by 8000h
        add     hl,de
        jr      NWIN
EVALQ:  VALUE
        ld      a,(STM)
        or      a
        jr      z,NWHT
NBLK:   ld      hl,8000h + VBIAS
        or      a
        sbc     hl,de
NWIN:   ld      bc,(ALPHA)              ; ALPHA - NMARG .. BETA + NMARG asks
        or      a
        sbc     hl,bc
        jr      nc,.up
        ld      bc,NMARG
        add     hl,bc
        jp      nc,EVDE
        jp      NASK
.up:    add     hl,bc
        ld      bc,(BETA)
        or      a
        sbc     hl,bc
        jp      c,NASK
        ld      bc,NMARG + 1
        sbc     hl,bc
        jp      nc,EVDE
        jp      NASK
        ENDM
        IF !FNOV                        ; (FNOV: in ovn.asm)
        NEVQ
        ENDIF
        MACRO   NEVAL
EVAL:   VALUE
        IF FNOV
        jp      NASK
        ENDIF
        ENDM
        MACRO   NEVD
EVALN:  VALUE
        call    NOWN
NBETA:  ld      bc,(BETA)
        call    NEAR
        jp      nc,EVDE
        IF FNOV
        jp      NASK
        ELSE
        jr      NASK
        ENDIF
EVALD:  VALUE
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
        IF FNOV
        jp      c,NASK
        ELSE
        jr      c,NASK
        ENDIF
        ld      a,(DEPTH)
        dec     a
        jr      z,.d2
        ld      a,(MFLAG)               ; behind a null move no other follows
        cp      0C0h
        jp      z,EVDE
        jr      NBETA
.d2:    ld      bc,150
        add     hl,bc
        ld      bc,(ALPHA)
        call    NEAR
        jp      nc,EVDE
        IF FNOV
        jp      NASK
        ELSE
        jr      NASK
        ENDIF
        ENDM
        IF !FNOV                        ; (FNOV: in ovn.asm)
        NEVD
        NEVAL
        ENDIF

; NASK: the network's value of the level at UNDOP. The plies before it whose sums do not stand yet are made with it; its own are not kept.
NASK:   ld      hl,(UNDOP)
        bit     4,h
        jr      z,EVVAL                 ; level 0
        ld      a,l
        or      RFROM + 1
        ld      l,a
        bit     3,(hl)
        jr      nz,EVVAL                ; asked before
        set     3,(hl)
        IF NCACH
        call    NCKEY                   ; (ncache.asm) CY: HL = the value, else the record as above
        jr      c,NASK1.kept
        ENDIF
        IF MACH = 2 && NSUM = 32
        ld      a,h
        cp      HIGH UNDO + 1
        jr      nc,NFAR                 ; from level 17 on
        ENDIF
NASK1:  dec     l
        ld      b,0                     ; B = the plies that wait
        bit     7,(hl)
        jr      nz,.go
.n0:    inc     b
        ld      a,l
        sub     10h
        ld      l,a
        jr      nc,$ + 3
        dec     h
        bit     4,h
        jr      z,.go                   ; level 0
        bit     7,(hl)
        jr      nz,.go
        set     7,(hl)
        jr      .n0
.go:    ld      hl,(UNDOP)
        ld      a,b
        dec     a
        jr      z,.one
        ld      a,h                     ; C = the level
        and     0Fh
        ld      c,a
        ld      a,l
        and     0F0h
        or      c
        rlca
        rlca
        rlca
        rlca
        inc     a
        ld      c,a
        call    NCALL
        jr      NPUT
.one:
        IF MACH = 0
        ld      a,(NCALL + 1)
        out     (0FEh),a
        ENDIF
        call    NETV1
.kept:  call    NCALL.scale
NPUT:   ld      hl,VBIAS
        add     hl,de
        ld      (VAL),hl
        jp      EVNET
        IF MACH = 2 && NSUM = 32
; NFAR: from level NSLOTS - 1 on there is one place for all, and the sums are made from the board
NFAR:   jr      nz,.far
        ld      a,l
        cp      LOW ((NX.NSLOTS - 2) << 4)
        jr      c,NASK1
.far:   ld      a,NX.NSLOTS - 1
        call    NX.NREFR
        ld      bc,NX.NSLOTS - 1
        call    NCALL
        jp      NPUT
        ENDIF
EVVAL:  ld      de,(VAL)
EVDE:   ld      a,d                     ; DE = VAL
        sub     HIGH VBIAS
        ld      d,a
        jp      EVNET

; NCALL: DE = the network's value, White's view, in centipawns; B plies wait, C = the level
NCALL:
        IF MACH = 0
        ld      a,0                     ; (NDATA) the routine's segment
        out     (0FEh),a
        ENDIF
        ld      a,b
        call    NETV
.scale: ld      d,h                     ; x NSCAL / 16: Xaver's centipawns, the whole part and the fraction apart, rounded down
        ld      e,l
        IF FSWT                         ; 41: x 2 + x 9 / 16; 28: x 1 + x 12 / 16
        ASSERT  NSCAL = 41 || NSCAL = 28
        add     hl,hl
        IF NSCAL = 28
        add     hl,de                   ; x 3
        ELSE
        nop
        ENDIF
        add     hl,hl
        add     hl,hl
        IF NSCAL = 28
        nop                             ; x 12
        ELSE
        add     hl,de                   ; x 9
        ENDIF
        REPT    4
        sra     h
        rr      l
        ENDR
        ex      de,hl
        IF NSCAL = 28
        nop
        ELSE
        add     hl,hl
        ENDIF
        add     hl,de
        ex      de,hl
        ret
        ELSE
        IF NSCF
        IF NSCF & 8
        add     hl,hl
        IF NSCF & 4
        add     hl,de
        ENDIF
        ENDIF
        IF NSCF & 12
        add     hl,hl
        IF NSCF & 2
        add     hl,de
        ENDIF
        ENDIF
        IF NSCF & 14
        add     hl,hl
        IF NSCF & 1
        add     hl,de
        ENDIF
        ENDIF
        REPT NSCS
        sra     h
        rr      l
        ENDR
        ex      de,hl
        ENDIF
        IF NSCI >= 2
        add     hl,hl
        ENDIF
        IF NSCI = 4
        add     hl,hl
        ENDIF
        IF NSCF
        add     hl,de
        ENDIF
        ex      de,hl
        ret
        ENDIF

; NFEW: few men (A = PHASE). Does not come back at a dead draw (FDEAD's rule, makemove.asm) and with a king alone (NBARE).
NFEW:
        IF FBKR
        cp      3
        IF FNOV
        jp      nc,NBARE
        ELSE
        jr      nc,NBARE
        ENDIF
        ENDIF
        ld      c,a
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
        jr      nz,.live
.dead:  pop     hl
        ld      hl,8000h
        ret
.live:
        IF !FBKR
        ret
        ELSEIF FNOV
        jp      NBARE
        ENDIF                           ; (else on into NBARE)

        IF FBKR
; NBARE: a king alone against a rook, a queen, two bishops, or bishop and knight (MUCAN): the network, trained on games that end before, does not find
; the mates. The value is 1,024 (so that the last man taken pays), the men and the mop-up's bonus; it is VAL from now on, and the
; caller of the evaluation gets it without the mop-up a second time. Comes back if the board is another. Clobbers all but IX, IY.
        MACRO   NBAREB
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
.k2:    ld      hl,VBIAS
        add     hl,de
        ld      (VAL),hl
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
        ENDM
        IF !FNOV
        NBAREB
        ENDIF
        ENDIF

        MACRO   NEVN
; NOWN, NOTHER: HL = VAL in DE for the side to move, for the other, biased by 8000h. Clobber A.
NOTHER: ld      a,(STM)
        xor     8
        jr      NOWN1
NOWN:   ld      a,(STM)
        or      a
NOWN1:  jr      nz,.n2
        ld      hl,8000h - VBIAS
        add     hl,de
        ret
.n2:    ld      hl,8000h + VBIAS
        or      a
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

        ENDM
        IF !FNOV                        ; (FNOV: in ovn.asm)
        NEVN
        ENDIF
; NSTART: level 0, before the first iteration: its sums from the board, its value
NSTART:
        IF MACH = 0
        ld      a,(NCALL + 1)
        out     (0FEh),a
        ld      hl,BRDH << 8
        ld      de,NETBRD
        ld      bc,80h
        ldir
        call    NETR
        ELSE
        call    NX.NINIT
        xor     a
        call    NX.NREFR
        IF NCACH
        call    NCKEY0
        ENDIF
        ENDIF
        ld      bc,0
        call    NCALL
        ld      hl,VBIAS
        add     hl,de
        ld      (VAL),hl
        ret

        IF MACH = 0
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
        ENDIF
; what a move gains for White that takes the man, by his code, centipawns
        IF LOW $ > 0E0h
        ALIGN   256
        ENDIF
NWORTH: DW      0,-100,-300,0,0,-320,-500,-950, 0,100,300,0,0,320,500,950
        ASSERT  2 * NMARG < 255
