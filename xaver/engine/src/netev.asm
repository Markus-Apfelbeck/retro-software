;==============================================================================
; netev.asm - the network's value in the search (FNET 2; the routine that computes it is xnetzx.asm)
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
;   from   bit 7: the level's sums stand in the network's table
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
        IF NZONES = 1
NETV1   EQU     NX.NETV1
        ENDIF
        ENDIF
RFROM   EQU     MFROM - CASTL           ; in a record
VBIAS   EQU     2000h
VASK    EQU     6000h
        ASSERT  NSCI = 1 || NSCI = 2 || NSCI = 4
        ASSERT  (MACH = 0 || MACH = 2 || N48) && FUN0 && !FUST && UNDLEN = 12 && MCAP = CASTL + 7 && (UNDO & 0FFFh) = 0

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
SWN3:   ld      bc,NMARG
        add     hl,bc
        jp      nc,EVDE
        jp      NASK
.up:    add     hl,bc
        ld      bc,(BETA)
        or      a
        sbc     hl,bc
        jp      c,NASK
SWN4:   ld      bc,NMARG + 1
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
        IF FTUN
EVALN:  VALUE
        call    NOWN
        call    NBETA
NASKS:  jp      nc,EVDE
        IF FNOV
        jp      NASK
        ELSE
        jr      NASK
        ENDIF
; EVALD: the network is asked where one of the tests this value serves is near: the reverse futility at every DEPTH, the futility at 1 and 2, behind no pass
; the null move, and in a null window razoring
EVALD:  VALUE
        call    NOWN
        push    hl
        ld      a,MARGR
        call    MARGIN
        ld      bc,(BETA)
        call    NEAR
        pop     hl
        jr      c,NASKS
        ld      a,(DEPTH)
        dec     a
        ld      a,MARGF
        jr      z,.last
        ld      a,(MFLAG)               ; behind a null move no other follows
        cp      0C0h
        push    hl
        call    nz,NBETA                ; (NC from the comparison when it is one)
        pop     hl
        jr      c,NASKS
        ld      a,(DEPTH)
        rra
        jr      c,.raz
        push    hl
        ld      a,MARGF
        call    NALPHA
        pop     hl
        jr      c,NASKS
.raz:   push    hl
        IF FNOV
        call    NULLW
        ELSE
        ld      hl,(ALPHA)
        inc     hl
        ld      bc,(BETA)
        or      a
        sbc     hl,bc
        ENDIF
        pop     hl
        jp      nz,EVDE
        ld      a,MARGZ
.last:  call    NALPHA
        jr      NASKS
        ELSE
EVALN:  VALUE
        call    NOWN
NBETA:
        IF NULE
SWU1:   ld      bc,-NULE
        add     hl,bc
        ENDIF
        ld      bc,(BETA)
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
        IF FTUN
        push    de
        call    RFSUB
        ELSE
        ld      a,(DEPTH)
        ld      b,a
        push    de
        ld      de,-RFPM
.d1:    add     hl,de
        djnz    .d1
        ENDIF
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
.d2:
SWF1:   ld      bc,FUTM
        add     hl,bc
        ld      bc,(ALPHA)
        call    NEAR
        jp      nc,EVDE
        IF FNOV
        jp      NASK
        ELSE
        jr      NASK
        ENDIF
        ENDIF
        ENDM
        IF !FNOV                        ; (FNOV: in ovn.asm)
        NEVD
        NEVAL
        ENDIF

        MACRO   FARJR cc, target        ; the mirrored code is too long for a relative jump
        IF N48M
        jp      cc,target
        ELSE
        jr      cc,target
        ENDIF
        ENDM
; NASK: the network's value of the level at UNDOP. The plies before it whose sums do not stand yet are made with it; its own are not kept.
NASK:   ld      hl,(UNDOP)
        bit     4,h
        FARJR   z, EVVAL               ; level 0
        ld      a,l
        or      RFROM + 1
        ld      l,a
        bit     3,(hl)
        FARJR   nz, EVVAL               ; asked before
        set     3,(hl)
        IF NCACH
        call    NCKEY                   ; (ncache.asm) CY: HL = the value, else the record as above
        jr      c,NASK1.kept
        ENDIF
        IF NZONES = 2
        ld      a,h
        cp      HIGH UNDO + 1
        jr      nc,NFAR                 ; from level 17 on
        ld      a,l
        cp      LOW ((NX.NSLOTS - 2) << 4)
        jr      nc,NFAR                 ; 15 and 16
        ELSEIF (MACH = 2 && NSUM = 32) || N48
        ld      a,h
        cp      HIGH UNDO + 1 - N48X
        FARJR   nc, NFAR                ; from level 17 on (16 places: looked at below)
        ENDIF
        IF N48M
NASK1:  dec     l
        ld      b,0                     ; B = the plies that wait: NETV marks those it keeps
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
        jr      z,.n0
.go:    ld      a,l                     ; the masks with which the sums were made that stand
        add     a,10h + NX.XMASK - NX.RF
        ld      l,a
        ld      h,NX.XMPG
        call    NX.NMASK
        cp      (hl)
        jr      nz,.anew
        ld      hl,(UNDOP)
        ld      a,b
        dec     a
        jr      z,.one
        call    ULEVEL
        ld      c,a
        call    NCALL
        jr      NPUT
; A king has crossed the middle since: the sums up to the asked level's are kept, the view turned round is made from the men there. Only the
; asked level stands from now on; those before it have one wrong view and go on waiting.
.anew:  xor     (hl)
        push    af
        call    NSAME
.k:     push    bc
        ld      a,c
        sub     b
        inc     a
        call    NX.RECORD
        call    NX.KEEP
        pop     bc
        djnz    .k
.same:  ld      hl,(UNDOP)
        ld      a,l
        or      RFROM
        ld      l,a
        set     7,(hl)
        ld      a,c
        call    NX.PLACE
        pop     af
        push    bc
        push    af
        bit     2,a
        call    nz,NX.REFV
        pop     af
        bit     3,a
        set     3,e
        call    nz,NX.REFV
        pop     bc
        call    NCALL
        jr      NPUT
        ELSE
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
        IF NZONES = 2
        call    NETV
        ELSE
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
        ENDIF
        ENDIF
        IF NZONES = 1
.one:
        IF MACH = 0
        ld      a,(NCALL + 1)
        out     (0FEh),a
        ENDIF
        call    NETV1
        ENDIF
.kept:  call    NCSCAL
NPUT:
        IF NMAT
        ld      hl,(MATV)               ; the men's worth beside the network's part
        add     hl,de
        ex      de,hl
        ENDIF
        IF FNUM = 2
        ld      a,(EPCN)                ; x 1.5 with BNLO to BNHI men, the half rounded down
        sub     BNLO
        cp      BNHI - BNLO + 1
        jp      nc,.size0
        ld      h,d
        ld      l,e
        sra     h
        rr      l
        add     hl,de
        ex      de,hl
        ELSEIF FNUM
        ld      hl,EPCN                 ; DE x (9 + S) / 16 for the count of men, S from the table, 7: as it is
        ld      a,(hl)
        add     a,LOW NUMTAB
        ld      l,a
        ld      h,HIGH NUMTAB
        ld      a,(hl)
        and     0Fh
        cp      7
        jp      z,.size0
        ld      h,d                     ; HL = DE x (S + 1) / 16, bit by bit from the lowest: never larger than 2 DE; then half of DE
        ld      l,e
        ld      b,4
.size1: rra
        jr      nc,.size2
        add     hl,de
.size2: sra     h
        rr      l
        djnz    .size1
        sra     d
        rr      e
        add     hl,de
        ex      de,hl
        ENDIF
.size0:
        ld      hl,VBIAS
        add     hl,de
        ld      (VAL),hl
        jp      EVNET
        IF NZONES = 2
; NFAR: from level NSLOTS - 1 on there is one place for all, and the sums are made from the men
NFAR:   ld      a,NX.NSLOTS - 1
        call    NX.NFROM
        jr      NASK1.kept
        ELSEIF (MACH = 2 && NSUM = 32) || N48
        IF N48M
; ULEVEL: A = the level of the record at UNDOP
ULEVEL: ld      a,(UNDOP + 1)
        and     0Fh
        ld      c,a
        ld      a,(UNDOP)
        and     0F0h
        or      c
        rlca
        rlca
        rlca
        rlca
        inc     a
        ret
        ENDIF
; NFAR: from level NSLOTS - 1 on there is one place for all, and the sums are made from the board
NFAR:   jr      nz,.far
        ld      a,l
        cp      LOW ((NX.NSLOTS - 2) << 4)
        FARJR   c, NASK1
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
        MACRO   NCALLM
NCALL:
        IF MACH = 0
        ld      a,0                     ; (NDATA) the routine's segment
        out     (0FEh),a
        ENDIF
        IF NZONES = 1
        ld      a,b
        call    NETV
        ENDIF
NCSCAL: ld      d,h                     ; x NSCAL / 16: Xaver's centipawns, the whole part and the fraction apart, rounded down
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
SWSC:   add     hl,de
        ENDIF
        ex      de,hl
        ret
        ENDIF
        ENDM
        IF !FTUN || MACH = 1            ; (with FTUN on the 128K behind the search, where no table's page is filled up behind it)
        NCALLM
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
        IFNDEF FKBN
        DEFINE FKBN 0                   ; 1: with bishop and knight the lone king is driven to a corner of the bishop's colour (KBNB)
        ENDIF
        IFNDEF FSTL
        DEFINE FSTL 0                   ; 1: a lone king to move, not in check and without a square, is a draw at once (LONE)
        ENDIF
        IF FKBN
; KBNB: MUBON for the lone king A, the other king B and the strong side C; if that has one bishop, knights and nothing else, the lone king's way
; to the nearer corner of the bishop's colour (0-7) stands for the distance from the centre. Keeps DE. In three parts, for the rooms there are.
        MACRO   KBNB1
KBNB:   ex      af,af'
        ld      a,LOW EPCN + 5
        or      c
        ld      l,a
        ld      h,EPCNH
        ld      a,(hl)                  ; bishops: one
        dec     a
        jr      nz,.no
        inc     l
        or      (hl)                    ; rook, queen, pawn: none
        inc     l
        or      (hl)
        res     2,l
        dec     l
        dec     l
        or      (hl)
        jr      nz,.no
        inc     l
        or      (hl)                    ; knights: any
        jp      nz,KBNC
.no:    ex      af,af'
        jp      MUBON
        ENDM
        IF MACH = 2
        MACRO   KBNB2
KBNC:   ld      a,c
        or      5
        push    bc
        ld      hl,BRD
        ld      b,h                     ; (more than the board: he is there)
        cpir
        pop     bc
        dec     l
        ld      a,l
        rrca
        rrca
        rrca
        rrca
        xor     l
        rrca                            ; CY: a light square
        ex      af,af'
        ld      c,a                     ; C = the lone king, for MUBON's end
        ex      af,af'
        ld      a,c
        jp      KBND
        ENDM
        MACRO   KBNB3
KBND:   jr      nc,.dark
        xor     7                       ; a8 and h1 become a1 and h8
.dark:  ld      l,a
        rrca
        rrca
        rrca
        rrca
        add     a,l
        and     0Fh                     ; file + rank: 0 or 14 in the corners
        sub     7
        jr      nc,.p
        neg
.p:     jp      KBNE
        ENDM
        MACRO   KBNB4
KBNE:   add     a,a
        add     a,a
        add     a,a
        add     a,a
        ASSERT  EPK1V = 16
        jp      MUBONN
        ENDM
        ELSE
        MACRO   KBNB2
KBNC:   ld      a,c
        or      5
        push    bc
        ld      hl,BRD
        ld      b,h                     ; (more than the board: he is there)
        cpir
        pop     bc
        dec     l
        ld      a,l
        rrca
        rrca
        rrca
        rrca
        xor     l
        rrca                            ; CY: a light square
        jp      KBND
        ENDM
        MACRO   KBNB3
KBND:   ex      af,af'
        ld      c,a                     ; C = the lone king, for MUBON's end
        ex      af,af'
        ld      a,c
        jr      nc,.dark
        xor     7                       ; a8 and h1 become a1 and h8
.dark:  ld      l,a
        rrca
        rrca
        rrca
        rrca
        add     a,l
        and     0Fh                     ; file + rank: 0 or 14 in the corners
        sub     7
        jr      nc,.p
        neg
.p:     add     a,a
        add     a,a
        add     a,a
        add     a,a
        ASSERT  EPK1V = 16
        jp      MUBONN
        ENDM
        ENDIF
        ENDIF
        IF N48M
; NSAME: C = the asked level; back only when plies wait. None does (B = 0) when a king went over the middle and came back two plies later: the
; level between was kept then, on the way to the later one, in the later one's views. HL: its masks, which become the asked ones.
        MACRO   NSAMEB
NSAME:  call    ULEVEL
        ld      c,a
        inc     b
        dec     b
        ret     nz
        ld      a,(NX.NMASKN + 1)
        ld      (hl),a
        pop     hl
        jp      NASK1.same
        ENDM
        ENDIF
        IF FSTL
; LONE: C = the strong side. If the lone king is to move, not in check, and every square around him is off the board or attacked, the caller of the
; evaluation gets the draw. Keeps C. Clobbers A, B, DE, HL.
        MACRO   LONEB
LONE:   ld      a,(STM)
        cp      c
        ret     z
        ld      l,a
        ld      a,c
        ld      (ATBY),a
        push    bc
        sla     l                       ; his slot: 0 or 16
        ld      h,PLISTH
        ld      e,(hl)
        ld      a,e
        call    ATTKD
        jr      nz,.room
        IF MACH = 2
        ld      hl,LONEDS
        ELSE
        ld      hl,.steps
        ENDIF
.next:  ld      a,(hl)
        or      a
        jr      z,.draw
        inc     hl
        push    hl
        add     a,e
        ld      c,a
        and     88h
        ld      a,c
        call    z,ATTKD
        pop     hl
        jr      nz,.next                ; (off the board: NZ too)
.room:  pop     bc
        ret
.draw:  pop     bc
        pop     hl
        pop     hl
        ld      hl,8000h
        ret
        IF MACH != 2
.steps: db      1,0FFh,10h,0F0h,0Fh,11h,0EFh,0F1h,0
        ENDIF
        ENDM
        MACRO   LONEST
LONEDS: db      1,0FFh,10h,0F0h,0Fh,11h,0EFh,0F1h,0
        ENDM
        ENDIF
        IFNDEF FKPR
        DEFINE FKPR 0                   ; 1: king and pawn against king by rule (KPKR)
        ENDIF
        IF FKPR
; KPKR: C = the strong side; if its only man is a pawn, the value by rule where the rule is sure, seen as if the pawn went up the board: a draw if the
; lone king takes it; won if he does not reach its last square in time, or if the other king is on one of the squares before it that decide
; (two ranks on, one from the fifth rank; no rook's pawn). Against the table of all 331,352 positions it speaks in 199,510 and errs in four, each a
; stalemate, which LONE has seen by then. In parts, for the rooms there are.
; E = the strong king, D = the lone one, L = the pawn, B = 1 if the lone king is to move.
        MACRO   KPKB1
KPKR:   ld      a,c
        or      LOW EPCN + 1
        ld      l,a
        ld      a,(hl)
        dec     a
        ret     nz                      ; one pawn
        inc     l
        or      (hl)
        inc     l
        inc     l
        inc     l
        or      (hl)
        ret     nz                      ; and nothing else
        push    bc
        ld      a,c
        or      1
        ld      hl,BRD
        ld      b,h                     ; (more than the board: it is there)
        cpir
        dec     l
        pop     bc
        push    bc
        ld      de,(PLIST)
        ld      a,(PLIST + 16)
        ld      d,a
        ld      a,c
        or      a
        jr      z,.white
        ld      a,l                     ; Black's pawn: the board upside down
        xor     70h
        ld      l,a
        ld      a,d
        xor     70h
        ld      h,a
        ld      a,e
        xor     70h
        ld      d,a
        ld      e,h
.white:
        ENDM
        MACRO   KPKB2
KPKS:   ld      a,(STM)
        xor     c
        rrca
        rrca
        rrca
        ld      b,a
        ld      a,l
        ld      h,e
        call    KDIST
        ld      (KPKO + 1),a
        ld      a,l
        ld      h,d
        call    KDIST
        sub     b
        ld      (KPKN + 1),a           ; the lone king's steps to the pawn once he has moved
        jr      nz,.run
        ld      a,(KPKO + 1)
        cp      2
        jr      nc,KPKDR
.run:   ld      a,d                     ; neither king before it?
        call    KPKBF
        jr      z,KPKK
        ld      a,e
        call    KPKBF
        jr      z,KPKK
        ld      a,l
        or      70h
        ld      h,d
        call    KDIST
        sub     b
        ld      c,a                     ; C = his steps to its last square
        ld      a,l
        cpl
        rrca
        rrca
        rrca
        rrca
        and     7
        cp      6
        jr      nz,.r2
        dec     a                       ; (its first step is a double one)
.r2:    cp      c
        jr      c,KPKW
        ENDM
        MACRO   KPKB3
KPKK:   ld      a,l
        and     7
        jr      z,KPKNO
        cp      7
        jr      z,KPKNO
        ld      a,e
        sub     l
        jr      c,KPKNO
        inc     a                       ; 16 x the ranks before the pawn + 0, 1 or 2
        ld      c,a
        and     0Fh
        cp      3
        jr      nc,KPKNO
        ld      a,c
        bit     6,l
        jr      z,.r5
        add     a,10h
.r5:    cp      20h
        jr      c,KPKNO
KPKN:  ld      a,0
        inc     a
KPKO:   cp      0
        jr      c,KPKNO
KPKW:   ld      a,l
        and     70h                     ; the further on, the better
        ld      de,600
        pop     bc
        ld      b,a
        ld      a,c
        push    af
        ld      a,b
        jp      NBEND
KPKNO:    pop     bc
        ret
KPKDR:  pop     bc
        pop     hl
        ld      hl,8000h
        ret
KPKBF:  cp     l                       ; Z: the king A stands before the pawn
        ret     c
        sub     l
        and     0Fh
        ret
        ENDM
; KDIST: A = a king's steps from square A to square H. Clobbers C, H.
        MACRO   KDIST1
KDIST:  sub     h
        add     a,77h                   ; the files' and the ranks' differences, each + 7
        ld      h,a
        rrca
        rrca
        rrca
        rrca
        call    KDIFF
        ld      c,a
        ld      a,h
        ENDM
        MACRO   KDIST2
KDIST2: call    KDIFF
        cp      c
        ret     nc
        ld      a,c
        ret
        ENDM
        MACRO   KDIST3
KDIFF:  and     0Fh
        sub     7
        ret     nc
        neg
        ret
        ENDM
        ENDIF
        MACRO   NBAREB
NBARE:  ld      hl,EPCN + 1
        call    .men
        ld      c,8                     ; C = the strong side
        jr      z,.weak
        ld      l,LOW EPCN + 9
        call    .men
        ret     nz
        ld      c,a
.weak:
        IF FSTL
        call    LONE
        ld      h,EPCNH
        ENDIF
        ld      a,LOW EPCN
        add     a,c
        ld      l,a
        call    MUCAN
        IF FKPR
        jp      nc,KPKR
        ELSE
        ret     nc
        ENDIF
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
.k1:
        IF FKBN
        call    KBNB
        ELSE
        call    MUBON
        ENDIF
NBEND:  add     a,e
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
SWN5:   ld      bc,NMARG
        add     hl,bc
        ld      a,h
        or      a
        ret     nz
        ld      a,l
SWN6:   cp      2 * NMARG + 1
        ret

        ENDM
; The tuned margins (FTUN), in the places where the 48K has room for them (xnet48.asm, ovl.asm)
        MACRO   NBETAB
; NBETA: CY: HL less NULE lies near BETA. NALPHA: CY: HL with the margin A at DEPTH lies near ALPHA. Clobber A, BC, HL.
NBETA:  ld      bc,-NULE
        add     hl,bc
        ld      bc,(BETA)
        jp      NEAR
        ENDM
        MACRO   NALPHAB
NALPHA: call    MARGIN
        ld      bc,(ALPHA)
        jp      NEAR
        ENDM
        MACRO   NULLWB
; NULLW: Z: the window is a null window. Clobbers BC, HL.
NULLW:  ld      hl,(ALPHA)
        inc     hl
        ld      bc,(BETA)
        or      a
        sbc     hl,bc
        ret
        ENDM
        MACRO   MARGINB
; MARGIN: HL gains the margin A (MARGR, MARGF, MARGZ) at DEPTH. Clobbers A, BC.
MARGIN: ld      bc,(DEPTH)              ; C = DEPTH
        add     a,c
        add     a,c
        ld      c,a
        ld      b,HIGH MARGT
        ld      a,(bc)
        inc     c
        push    af
        ld      a,(bc)
        ld      b,a
        pop     af
        ld      c,a
        add     hl,bc
        ret
        ASSERT  HIGH MARGT = HIGH (MARGTE - 1)
MARGT:  DW      -RFM1, -RFM2, -RFM3, FUTM, FUT2, RAZ2, RAZ3
MARGTE:
MARGR   EQU     LOW MARGT - 2           ; reverse futility, DEPTH 1 to 3
MARGF   EQU     LOW MARGT + 4           ; futility, DEPTH 1 and 2
MARGZ   EQU     LOW MARGT + 6           ; razoring, DEPTH 2 and 3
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
        IF NZONES = 1
        xor     a
        call    NX.NREFR
        ENDIF
        IF NCACH
        call    NCKEY0
        ENDIF
        ENDIF
        IF NZONES = 2
        xor     a
        call    NX.NFROM
        call    NCALL
        ELSE
        ld      bc,0
        call    NCALL
        ENDIF
        IF FNUM
        call    MATCNT                  ; (keeps DE)
        jp      NPUT                    ; the root's value is sized too (EVNET's answer goes unused)
        ELSE
        IF NMAT
        call    MATCNT
        add     hl,de
        ex      de,hl
        ENDIF
        ld      hl,VBIAS
        add     hl,de
        ld      (VAL),hl
        ret
        ENDIF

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
        IF NMAT
NWORTH: DW      0,-WORTHP,-WORTHN,0,0,-WORTHB,-WORTHR,-WORTHQ, 0,WORTHP,WORTHN,0,0,WORTHB,WORTHR,WORTHQ
; MATCNT: HL = MATV = the men's worth, White's less Black's, from the counts. Clobbers A, BC; keeps DE.
MATCNT: push    de
        ld      hl,0
        ld      c,15
.m:     ld      a,c
        add     a,a
        add     a,LOW NWORTH
        ld      e,a
        ld      d,HIGH NWORTH
        ld      a,(de)
        ld      b,a
        inc     e
        ld      a,(de)
        ld      d,a
        ld      e,b
        ld      b,HIGH EPCN
        ld      a,c
        or      LOW EPCN
        push    bc
        ld      c,a
        ld      a,(bc)
        ld      b,a
        or      a
        jr      z,.n
.a:     sbc     hl,de                   ; (NC: no sum leaves 16 bits' signed range, CY is cleared below)
        or      a
        djnz    .a
.n:     pop     bc
        dec     c
        jr      nz,.m
        ld      (MATV),hl
        pop     de
        ret
; MATCHG: MATV gains the entry of the man A in NWORTH, MATCH2 loses it. Clobber A, HL.
MATCHG: call    MATENT
        ld      a,(MATV)
        add     a,(hl)
        ld      (MATV),a
        inc     l
        ld      a,(MATV+1)
        adc     a,(hl)
        ld      (MATV+1),a
        ret
MATCH2: call    MATENT
        ld      a,(MATV)
        sub     (hl)
        ld      (MATV),a
        inc     l
        ld      a,(MATV+1)
        sbc     a,(hl)
        ld      (MATV+1),a
        ret
MATENT: add     a,a
        add     a,LOW NWORTH
        ld      l,a
        ld      h,HIGH NWORTH
        ret
        ELSE
NWORTH: DW      0,-100,-300,0,0,-320,-500,-950, 0,100,300,0,0,320,500,950
        ENDIF
        ASSERT  2 * NMARG < 255
