;==============================================================================
; xnetzz.asm - the network's value on the ZX Spectrum 128K (FNET 2, MACH 2, NZONES 2): two mirrored views of 32 sums, two sets of rows a view
;
; A view is one side's sight of the board: its own men first, the board turned so that its own first rank is the first. Its king always stands
; on files a to d; when he crosses to e to h, the files change places (L XOR 7). Beyond the king's second rank the view uses a second
; set of rows, its zone 1. A king's move that changes the half of the board or the zone makes the view anew from the men; every
; other move changes one row or two.
;
; NETV makes the sums of the plies that no node has asked for yet, then the value of the last one in one pass: a sum is the parent's, less the
; leaving row, plus the coming one, and goes straight into the table of products; it is not kept. One question in three meets a view that has
; to be made anew. It is made for the parent, whose other children need it too, unless the last move itself changed it.
;
;   Rows:   12 men x 64 squares x 2 zones, turned round: sum k of every row is in page k, so H names the sum and L the row. Three groups of
;           16 pages: D000h a view's own N B R K, E000h the other side's, F000h both sides' queens and pawns. L = 40h x the man's place in his
;           group + 8 x rank + file. Sums 0-15 of zone 0 are in bank NB1, 16-31 in bank NB2, 0-15 of zone 1 in bank NB3. The sums 16-31
;           of zone 1 fill the three banks' first 4 KB: the group D in NB1, E in NB2, F in NB3, each from C000h on (SEL).
;           No pawn stands on ranks 1 and 8, and their bytes are used otherwise: FE80h-FE82h, FEFEh and FEFFh by the program's interrupt, as in
;           every bank; F084h, F184h .. FF84h (zone 1's second half: C084h ..) are the sums of the empty board.
;   Table:  one for all sums, PRODT, in bank 2. Of 16 sums five count the other way: 8-11 and 15 (netzones.py orders them).
;   Sums:   64 bytes a ply (White's view 0-15, Black's 0-15, then 16-31 the same), in the lower halves of the pages of piece codes 1-3, 5-7,
;           9 and 10 in ZB2: 16 slots. Plies from 15 up share the last one and are made from the men each time (one question in 5,000).
;   Moves:  Xaver's undo records at UNDO, 16 bytes each: +7 the man taken, +8 his slot, + RF from, to, flag, mover. Bit 3 of the squares and
;           bit 7 of from are the engine's marks (netev.asm).
;   In:     B = the plies that wait (up to and with the asked one; 0 if its own sums stand), HL = the asked ply's record. Out: HL, the value for White
;           without the men's worth.
;
; What is read or written while the rows' banks are at C000h lies in bank 2 (8000h-BFFFh); interrupts stay on, the stack is the small one in bank 5
; (macros.asm TSTKIN). The squares' and the men's tables are read before, in bank 0, in places that a move's set-up uses too, so NINIT makes them
; at the start of every THINK.
;==============================================================================
        MODULE  NX
        ASSERT  NSUM = 32 && MACH = 2 && FSTK && !FPST && NCACH && FASTC
        IFNDEF FBNK
        DEFINE FBNK 0
        ENDIF
        IFNDEF FVKP
        DEFINE FVKP 0                   ; 1: the last sums of every view are kept (viewkeep.asm)
        ENDIF
BUFSQ   EQU     7E80h                   ; FVKP: the men's squares by slot, and their codes, where the stack in bank 5 never reaches
BUFCD   EQU     BUFSQ + 32
PROMO   EQU     RUNS + 78h              ; FVKP: not 0: a pawn was promoted on the way here
NB1     EQU     1
NB2     EQU     3 + 3 * FBNK            ; FBNK 1: the second half of zone 0, asked for at nearly every value, in the fast bank 6
NB3     EQU     6 - 3 * FBNK
TEMP    EQU     OVLA2 + 0E0h            ; 16 sums on the way
WIN     EQU     0C0h
MOVES   EQU     UNDO
RF      EQU     MFROM - CASTL
SLOT    EQU     64
NSLOTS  EQU     16
NROWS   EQU     4                       ; so many plies at most are made from their moves
RUNS    EQU     ZB2 + 0E00h             ; the men as code (LISTM): 18 places of LD L,n / ADD A,(HL) for the first 16 slots, 17 for the others
RUN2    EQU     RUNS + 57
VIEWS   EQU     RUNS + 72h              ; White's view: the zone, the mode, the mask of the files; Black's the same
VIEWB   EQU     VIEWS + 3
CHANGE  EQU     RUNS + 79h              ; by view the last king's move that changed it: its record's low byte + 1, or 0
LEVEL   EQU     RUNS + 7Bh              ; the value's ply (its slot)
NWAIT   EQU     RUNS + 7Ch              ; the plies that wait before it
PRODT   EQU     ZB2 + 800h              ; the table of products, a page (NINIT)
ROWS    EQU     ZB2 + 0D00h             ; 4 plies of 32 bytes, the value's ply always the last: +0 the kind (WHERE), then a byte for each man:
LASTR   EQU     ROWS + 60h              ;   +4 L in White's view, +0Ch H, +14h L in Black's, +1Ch H
NULROW  EQU     ROWS + 1                ; a row that comes and leaves: +0, +1 its L, +8 its page, in bytes that no ply's rows use
SQL     EQU     INBUF                   ; by 0x88 square: 8 x rank + file; SQL + 80h: the same with the board upside down
NSTRT   EQU     0F084h                  ; the sums of the empty board, a page apart
        ASSERT  OVLA2E <= TEMP && (LOW TEMP & 1Fh) = 0
        ASSERT  LOW SQL = 0 && LOW MOVES = 0 && RF = 0Ch && MCAP = CASTL + 7 && MCSL = MCAP + 1 && LOW PLIST = 0
; the modes
MSTAND  EQU     1                       ; its own sums are in its slot
MPARENT EQU     80h                     ; the parent's sums are made from the men first
MOWN    EQU     81h                     ; its own are made from the men

        MACRO   NBANK N
        ld      a,ZXRAM + N
        SEGOUT
        ENDM
        MACRO   ROWSOUT
        ld      a,ZXRAM
        SEGOUT
        ENDM

        MACRO   ROWL MASK               ; (DE) = L of the man C (+ 20h: Black's view) on the square HL (+ 80h)
        ld      a,(bc)
        add     a,(hl)
!MASK:  xor     0
        ld      (de),a
        ENDM
        MACRO   LEAVES MW, MB           ; the man C - 20h leaves (from); his pages are the coming man's
        ld      l,(ix + RF)
        res     7,l
        res     5,c
        ROWL    MW
        set     5,c
        set     7,l
        set     4,e
        ROWL    MB
        res     4,e
        inc     e
        ENDM
        MACRO   ADDRL MW, MB            ; the same on the square L; C += 20h
        ROWL    MW
        set     4,c
        set     3,e
        ld      a,(bc)
        ld      (de),a                  ; H
        set     5,c
        set     4,e
        ld      a,(bc)
        ld      (de),a                  ; H in Black's view
        res     4,c
        res     3,e
        set     7,l
        ROWL    MB
        res     4,e
        inc     e
        ENDM

; WHERE: the row addresses of the B plies up to the record at HL, the last one's at LASTR, for both views as their kings stand now, and in CHANGE
; the king's moves among them that changed a view. Out: IX = the last record.
; The kind: 2 quiet move, 3 capture, 4 castling, 5 a pawn becomes a knight, a bishop or a rook, 6 the same with a capture (a queen: 2 or 3)
        MACRO   NXWHERE
WHERE:  ld      a,b
        dec     a
        rrca
        rrca
        rrca
        rrca                            ; 16 x (B - 1)
        ld      e,a
        ld      a,l
        sub     e
        ld      l,a
        jr      nc,$ + 3
        dec     h
        push    hl
        pop     ix                      ; IX = the first ply's record
        ld      a,LOW LASTR
        sub     e
        sub     e
        ld      e,a
        ld      d,HIGH ROWS
        ld      h,HIGH SQL
.ply:   push    bc
        ld      c,(ix + RF + 3)
        ld      a,c
        and     7
        cp      3
        call    z,KINGM
        ld      b,HIGH MANT
        ld      a,(ix + RF + 2)
        and     0C7h
        jp      nz,.odd
        ld      a,(ix + 7)
        add     a,0FFh                  ; CY: a man is taken
        ld      a,2
        adc     a,0
        ld      (de),a
        set     2,e
        ld      l,(ix + RF + 1)
        ADDRL   MWW1, MWB1
        LEAVES  MWW2, MWB2
        ld      a,(ix + 7)
        or      a
        jp      z,.next
.taken: ld      c,a
        ld      l,(ix + RF + 1)
.last:  call    .addr
.next:  pop     bc
        dec     b
        ret     z
        ld      a,b
        ld      bc,10h
        add     ix,bc
        ld      b,a
        ld      a,e
        and     0E0h
        add     a,20h
        ld      e,a
        jp      .ply
.addr:  ADDRL   MWW3, MWB3
        ret
.odd:   ld      l,(ix + RF + 1)
        add     a,a
        jr      c,.ep
        jp      m,.castle
        rrca                            ; a promotion: the kind 2 or 3 for a queen, whose rows share the pawns' pages, else 5 or 6
        ld      c,a
        xor     7
        jr      z,.queen
        ld      a,3
.queen: add     a,2
        push    af
        ld      a,(ix + 7)
        add     a,0FFh                  ; CY: a man is taken
        pop     hl
        ld      a,h
        ld      h,HIGH SQL
        adc     a,0
        ld      (de),a
        set     2,e
        ld      a,(ix + RF + 3)
        and     8
        or      c
        ld      c,a
        ld      l,(ix + RF + 1)
        call    .addr
        ld      c,(ix + RF + 3)
        ld      l,(ix + RF)
        res     7,l
        call    .addr
        ld      a,(ix + 7)
        or      a
        jp      nz,.taken
        jp      .next
.ep:    ld      a,3
        call    .mover
        ld      a,(ix + RF + 3)         ; the pawn taken: behind the square
        xor     8
        ld      c,a
        ld      a,(ix + RF + 1)
        xor     10h
        ld      l,a
        jp      .last
.castle: ld     a,4
        call    .mover
        ld      a,(ix + RF + 3)
        and     8
        or      6
        ld      c,a
        ld      a,(ix + RF + 1)
        dec     a                       ; king's side: the rook from + 1 to - 1; queen's side: from - 2 to + 1
        bit     2,(ix + RF + 1)
        jr      nz,.k1
        add     a,2
.k1:    ld      l,a
        call    .addr
        res     5,c
        ld      a,(ix + RF + 1)
        inc     a
        bit     2,(ix + RF + 1)
        jr      nz,.k2
        sub     3
.k2:    ld      l,a
        jp      .last
.mover: ld      (de),a
        set     2,e
        call    .addr
        LEAVES  MWW4, MWB4
        ret
        ENDM
        MACRO   NXWHERF
; FROW: the same with a straight way for the last ply, which is the only one three times in four. A plain move or capture is read once through HL:
; B, C = its squares, DE = the man in MANT, HL = SQL; IX is set only where someone reads it (a king's move, the odd kinds, earlier plies).
WHERE:  ld      a,b
        dec     a
        jr      nz,.many
.one:   ld      a,l
        add     a,7
        ld      l,a
        ld      a,(hl)
        ex      af,af'                  ; A' = the man taken
        ld      a,l
        add     a,RF - 7
        ld      l,a
        ld      c,(hl)
        inc     l
        ld      b,(hl)
        inc     l
        ld      a,(hl)
        and     0C7h
        jr      nz,.oddone
        res     7,c                     ; (the mark of a square 'from' whose level's sums stand)
        inc     l
        ld      a,(hl)
        ld      e,a
        and     7
        cp      3
        call    z,WKING
        ld      d,HIGH MANT
        ld      h,HIGH SQL
        ld      l,b
        ROWN    MWW1, LASTR + 4
        ld      l,c
        ROWN    MWW2, LASTR + 5
        set     4,e
        ld      a,(de)
        ld      (LASTR + 0Ch),a         ; H
        set     5,e
        ld      a,(de)
        ld      (LASTR + 1Ch),a         ; H in Black's view
        res     4,e
        set     7,b
        set     7,c
        ld      l,b
        ROWN    MWB1, LASTR + 14h
        ld      l,c
        ROWN    MWB2, LASTR + 15h
        ex      af,af'
        or      a
        ld      c,a
        ld      a,2
        jr      z,.kind
        ld      l,b
        res     7,l
        ld      b,d
        ld      de,LASTR + 6
        call    .addr
        ld      a,3
.kind:  ld      (LASTR),a
        ret
.oddone: ld     a,l
        and     0F0h
        ld      l,a
        push    hl
        pop     ix
        ld      b,1
        ld      e,LOW LASTR
        jr      .start
.many:  rrca
        rrca
        rrca
        rrca                            ; 16 x (B - 1)
        ld      e,a
        ld      a,l
        sub     e
        ld      l,a
        jr      nc,$ + 3
        dec     h
        push    hl
        pop     ix                      ; IX = the first ply's record
        ld      a,LOW LASTR
        sub     e
        sub     e
        ld      e,a
.start: ld      d,HIGH ROWS
        ld      h,HIGH SQL
.ply:   push    bc
        ld      c,(ix + RF + 3)
        ld      a,c
        and     7
        cp      3
        call    z,KINGM
        ld      b,HIGH MANT
        ld      a,(ix + RF + 2)
        and     0C7h
        jr      nz,.odd
        ld      a,(ix + 7)
        add     a,0FFh                  ; CY: a man is taken
        ld      a,2
        adc     a,0
        ld      l,(ix + RF + 1)
        call    .mover
.more:  ld      a,(ix + 7)
        or      a
        jr      z,.next
        ld      c,a
        ld      l,(ix + RF + 1)
.last:
!WLAST: call    .addr
.next:  pop     bc
        dec     b
        ret     z
        ld      a,b
        ld      bc,10h
        add     ix,bc
        ld      b,a
        dec     a
        jr      nz,.on
        push    ix
        pop     hl
        jp      .one
.on:    ld      a,e
        and     0E0h
        add     a,20h
        ld      e,a
        jr      .ply
.addr:
!WADDR: ADDRL   MWW3, MWB3
        ret
.odd:   ld      l,(ix + RF + 1)
        add     a,a
        jp      c,WEP
        jp      m,WCASTL
        rrca                            ; a promotion: the kind 2 or 3 for a queen, whose rows share the pawns' pages, else 5 or 6
        ld      c,a
        xor     7
        jr      z,.queen
        ld      a,3
.queen: add     a,2
        push    af
        ld      a,(ix + 7)
        add     a,0FFh                  ; CY: a man is taken
        pop     hl
        ld      a,h
        ld      h,HIGH SQL
        adc     a,0
        ld      (de),a
        set     2,e
        ld      a,(ix + RF + 3)
        and     8
        or      c
        ld      c,a
        ld      l,(ix + RF + 1)
        call    .addr
        ld      c,(ix + RF + 3)
        ld      l,(ix + RF)
        res     7,l
        call    .addr
        jp      .more
.mover:
!WMOVER: ld     (de),a
        set     2,e
        call    .addr
        LEAVES  MWW4, MWB4
        ret
        ENDM
        MACRO   NXWEP                   ; an en passant capture
WEP:    ld      a,3
        call    WMOVER
        ld      a,c                     ; the pawn taken, behind the square (C = the mover + 20h)
        xor     28h
        ld      c,a
        ld      a,(ix + RF + 1)
        xor     10h
        ld      l,a
        jp      WLAST
        ENDM
        MACRO   NXWODD
; two rare parts of WHERE that lie elsewhere
WCASTL: ld      a,4
        call    WMOVER
        ld      a,(ix + RF + 3)
        and     8
        or      6
        ld      c,a
        ld      a,(ix + RF + 1)
        dec     a                       ; king's side: the rook from + 1 to - 1; queen's side: from - 2 to + 1
        bit     2,(ix + RF + 1)
        jr      nz,.k1
        add     a,2
.k1:    ld      l,a
        call    WADDR
        res     5,c
        ld      a,(ix + RF + 1)
        inc     a
        bit     2,(ix + RF + 1)
        jr      nz,.k2
        sub     3
.k2:    ld      l,a
        jp      WLAST
; WKING: the last ply's mover E is a king, HL = the record + RF + 3: IX = the record, KINGM. Keeps BC, DE, AF'; clobbers AF, HL.
WKING:  push    bc
        push    hl
        ld      a,l
        and     0F0h
        ld      l,a
        ex      (sp),hl
        pop     ix
        ld      c,e
        call    KINGM
        pop     bc
        ret
        ENDM
        MACRO   ROWN MASK, at           ; (at) = L of the man DE on the square HL
        ld      a,(de)
        add     a,(hl)
!MASK:  xor     0
        ld      (at),a
        ENDM

        MACRO   NXKING
; KINGS: the zones and the masks of both views, when a king stands elsewhere than the last time. Clobbers AF, BC, HL.
KINGS:  ld      a,(PLIST)
!KSEENW: cp     0FFh
        call    nz,.white
        ld      a,(PLIST + 16)
!KSEENB: cp     0FFh
        ret     z
        ld      (KSEENB + 1),a
        xor     70h
        ld      hl,VIEWB
        call    .view
        ld      (MWB1 + 1),a
        ld      (MWB2 + 1),a
        ld      (MWB3 + 1),a
        ld      (MWB4 + 1),a
        ret
.white: ld      (KSEENW + 1),a
        ld      hl,VIEWS
        call    .view
        ld      (MWW1 + 1),a
        ld      (MWW2 + 1),a
        ld      (MWW3 + 1),a
        ld      (MWW4 + 1),a
        ret
.view:  ld      c,l
        call    KINGK
        ld      l,c
        rlca
        ld      (hl),0
        rl      (hl)                    ; the zone
        inc     l
        inc     l
        rrca                            ; (bit 2 again: on files e to h)
        and     4
        jr      z,.a
        ld      a,7
.a:     ld      (hl),a
        ret
        ENDM
        MACRO   NXKINGM
; KINGK: A = bit 7: the king on the own side's square A stands beyond the second rank, bit 2: on files e to h. Clobbers L.
KINGK:  ld      l,a
        and     70h
        add     a,60h
        xor     l
        and     80h
        xor     l
        and     84h
        ret
; KINGM: the king C moves in the record IX: it is noted if that changes his view. Clobbers AF, BC, L.
KINGM:  ld      b,70h                   ; the squares as White sees them
        bit     3,c
        jr      nz,.b
        ld      b,0
.b:     ld      a,(ix + RF)
        xor     b
        push    bc
        call    KINGK
        pop     bc
        ld      c,a
        ld      a,(ix + RF + 1)
        xor     b
        call    KINGK
        xor     c
        ld      c,(ix + RF + 3)
        ret     z
        ld      a,ixl
        inc     a
        bit     3,c
        jr      nz,.black
        ld      (CHANGE),a
        ret
.black: ld      (CHANGE + 1),a
        ret
        ENDM
        MACRO   NXMODES
; MODES: HL = CHANGE's two bytes, not both 0; IX = the asked record. Sets the changed views' modes and takes back the marks of the plies whose sums
; were not made: all that wait but the parent, and the parent too if a changed view does not make it.
MODES:  ld      a,(ix + RF + 2)
        and     0C7h
        ld      d,a                     ; no plain move: a changed view is made for the asked ply itself
        ld      e,ixl
        inc     e
        ld      b,0                     ; B > 0: the parent's marks go too
        ld      a,l
        ld      c,h
        ld      hl,VIEWS + 1
        call    .view
        ld      a,c
        ld      l,LOW VIEWB + 1
        call    .view
        ld      hl,0
        ld      (CHANGE),hl
        ld      a,(NWAIT)
        ld      c,b
!UNMARK: or     a                       ; the marks of the A plies before IX, but of the first if C = 0
        ret     z
        ld      b,a
        push    ix
        pop     hl
        ld      a,l
        or      RF
        ld      l,a
.u:     ld      a,l
        sub     10h
        ld      l,a
        jr      nc,$ + 3
        dec     h
        ld      a,c
        ld      c,1
        or      a
        jr      z,.n
        res     7,(hl)
.n:     djnz    .u
        ret
.view:  or      a
        ret     z
        ld      (hl),MPARENT
        cp      e
        jr      z,.own
        ld      a,d
        or      a
        ret     z
.own:   ld      (hl),MOWN
        inc     b
        ret
        ENDM
        MACRO   NXLIST
        IF FVKP
; LIST0: BUFSQ = the men's squares on the board of the view: B's bit 0: as it is, else before the last move, a plain one. PROMO, and with it BUFCD. Keeps
; BC, HL. Bank 0 is in.
LIST0:  push    hl
        push    bc
        ld      hl,(UNDOP)
        ld      a,l
        or      RF + 2
        ld      l,a
.way:   bit     4,h                     ; (the records start at a multiple of 1000h)
        ld      a,0
        jr      z,.known
        ld      a,(hl)
        and     7
        jr      nz,.known
        ld      a,l
        sub     10h
        ld      l,a
        jr      nc,.way
        dec     h
        jr      .way
.known: ld      (PROMO),a
        push    af
        ld      hl,PLIST
        ld      de,BUFSQ
        ld      bc,32
        ldir
        pop     af
        or      a
        call    nz,CODES
        pop     bc
        push    bc
        bit     0,b
        jr      nz,.now
        ld      hl,(UNDOP)
        ld      a,7
        add     a,l
        ld      l,a
        ld      b,(hl)                  ; the man taken
        inc     l
        ld      c,(hl)                  ; his slot
        set     2,l                     ; RF
        ld      e,(hl)
        inc     l
        ld      a,(hl)
        and     77h
        ld      l,a
        ld      d,a
        ld      h,SLTH
        ld      a,(hl)                  ; the mover's
        add     a,LOW BUFSQ
        ld      l,a
        ld      h,HIGH BUFSQ
        ld      a,e
        and     77h
        ld      (hl),a
        ld      a,b
        or      a
        jr      z,.now
        ld      a,c
        add     a,LOW BUFSQ
        ld      l,a
        ld      (hl),d
        set     5,l
        ld      (hl),b
.now:   pop     bc
        pop     hl
        ret
        ELSE
; LISTM: the men of a view as code: C = 0 White's or 10h Black's, B the mode, HL = the view's mask. White's men (slots 0-15) of the first group fill
; RUNS from the front, his queens and pawns and the empty board's sum from its end, Black's RUN2 the same; the ends are found by .w, .b and the
; jump between the two lists. Bank 0 is in. Clobbers all but DE', HL', IY.
LISTM:  ld      a,(hl)
        ld      (LMASK + 1),a
        ld      a,c
        add     a,a
        ld      (LGROUP + 1),a      ; 20h
        add     a,a
        add     a,a
        ld      (LSIDE + 1),a       ; 80h
        ld      hl,0FFFFh
        bit     0,b
        jr      nz,.now
        ld      hl,(UNDOP)              ; the board before the last move: the mover on from, the man taken on to
        ld      a,7
        add     a,l
        ld      l,a
        ld      a,(hl)
        inc     l
        ld      b,(hl)                  ; his slot
        ld      (LCODE + 1),a
        or      a
        jr      nz,$ + 4
        ld      b,0FFh
        set     2,l                     ; RF
        ld      a,(hl)
        inc     l
        ld      l,(hl)
        and     77h
        ld      (LFROM + 1),a
        ld      a,l
        and     77h
        ld      l,a
        ld      (LON + 1),a
        ld      h,b
.now:   ld      a,l
        ld      (LTO + 1),a
        ld      a,h
        ld      (LSLOT + 1),a
        ld      ix,PLIST
        exx
        ld      bc,RUNS + 3 * 16 + 1
        exx
        ld      hl,(LISTW)
        ld      de,RUNS + 1
        call    LISTR
        ld      (LISTW),a
        exx
        ld      a,c
        add     a,2
        ld      (NQP + 1),a             ; his first queen or pawn
        ld      bc,RUN2 + 3 * 16 + 1
        exx
        ld      hl,(LISTB)
        ld      de,RUN2 + 1
        call    LISTR
        ld      (LISTB),a
        exx
        ld      a,c
        add     a,2
        ld      (RUN2 - 2),a
        exx
        ret
        ENDIF
        ENDM
        MACRO   NXLISTR
        IF FVKP
; CODES: BUFCD = the men by slot, 0: none
CODES:  ld      de,BUFCD
        ld      hl,PLIST
        ld      b,32
.c:     ld      a,(hl)
        push    hl
        ld      l,a
        ld      h,BRDH
        ld      a,(hl)                  ; (80h beside the board, where CCh is)
        and     0Fh
        ld      (de),a
        pop     hl
        inc     l
        inc     e
        djnz    .c
        ret
        ELSE
; LISTR: 16 slots from IX on; HL = where the list ended the last time, DE = its first number's place. Out: A = the low byte of its end
LISTR:  ld      (hl),2Eh
.man:   ld      a,(ix + 0)
        cp      0CCh
        jr      z,.gone
        ld      l,a
        ld      h,BRDH
        ld      b,(hl)
!LTO:   cp      0FFh
        jr      nz,.put
!LFROM: ld      l,0
.put:   call    LMAN
.next:  inc     ixl
        ld      a,ixl
        and     0Fh
        jr      nz,.man
        dec     e
        ld      a,0C9h
        ld      (de),a
        ld      a,e
        ret
.gone:  ld      a,ixl
!LSLOT: cp      0FFh
        jr      nz,.next
!LCODE: ld      b,0
!LON:   ld      l,0
        jr      .put
        ENDIF
        ENDM
        MACRO   NXLMAN
        IF FVKP
; LISTM: the changed rows of the view C, B the mode, HL = the view's mask, as code for ANEW. Bank 0 is in, bank 7 afterwards. Clobbers all but the other set.
LISTM:  call    LIST0
        NBANK   NVBANK
        jp      DIFF
        ELSE
; LMAN: the man B on the square L
LMAN:   ld      a,l
!LSIDE: or      0
        ld      l,a
        ld      h,HIGH SQL
        ld      a,b
!LGROUP: or     0
        ld      c,a
        ld      b,HIGH MANT
        ld      a,(bc)
        add     a,(hl)
!LMASK: xor     0
        ld      l,a
        set     4,c
        ld      a,(bc)
        cp      WIN + 30h
        ld      a,l
        jr      z,.qp
        ld      (de),a
        inc     e
        inc     e
        inc     e
        ret
.qp:    exx
        ld      (bc),a
        dec     c
        dec     c
        dec     c
        exx
        ret
        ENDIF
        ENDM
        MACRO   NXINIT
; NINIT: the squares' table, the products, the lists' frame. The kings count as not seen.
NINIT:  ld      hl,SQL
.s:     ld      a,l
        bit     7,a
        jr      z,.w
        xor     70h                     ; from 80h on upside down
.w:     ld      b,a
        and     70h
        rrca
        ld      c,a
        ld      a,b
        and     7
        or      c
        ld      (hl),a
        inc     l
        jr      nz,.s
        IF FVKP
        ld      (TSPS),sp               ; whether the kept sums hold (interrupts are on: the small stack)
        ld      sp,TSTK
        call    CODES
        NBANK   NVBANK
        call    ROOTS
        ROWSOUT
        ld      sp,(TSPS)
        ld      b,0
        ELSE
        ld      hl,RUNS
        ld      b,18 + 1 + 17 + 1
.f:     ld      (hl),2Eh                ; LD L,n
        inc     l
        ld      (hl),84h                ; (the last of White's: the empty board's sum)
        inc     l
        ld      (hl),86h                ; ADD A,(HL)
        inc     l
        djnz    .f
        ENDIF
        ld      hl,VIEWS
.z:     ld      (hl),b
        inc     l
        jp      p,.z
        ld      hl,NULROW
        ld      (hl),b
        inc     l
        ld      (hl),b
        ld      l,LOW NULROW + 8
        ld      (hl),WIN + 10h
        IF !FVKP
        ld      a,0C3h                  ; JP to Black's queens and pawns
        ld      (RUN2 - 3),a
        ld      a,HIGH RUN2
        ld      (RUN2 - 1),a
        ld      a,0C9h                  ; RET
        ld      (RUN2 + 51),a
        ld      a,LOW RUNS
        ld      (LISTW),a
        ld      a,LOW RUN2
        ld      (LISTB),a
        ENDIF
        ld      a,0FFh
        ld      (KSEENW + 1),a
        ld      (KSEENB + 1),a
        ENDM
        MACRO   NXPRODT
PRODS:
        ld      hl,PRODT                ; 0 up to OFFSET, then the 47 products of XPRODS, then the greatest
        ld      b,OFFSET + 1
        xor     a
.p1:    ld      (hl),a
        inc     l
        djnz    .p1
        ex      de,hl
        ld      hl,XPROD
        ld      c,47
        ldir
        ex      de,hl
.p2:    ld      (hl),XTOP
        inc     l
        jr      nz,.p2
        ret
        ENDM
        MACRO   NXMENT
; by Xaver's piece codes: 1 P, 2 N, 3 K, 5 B, 6 R, 7 Q, + 8 for Black
        db      0,80h,0,0C0h,0,40h,80h,0, 0,0C0h,0,0C0h,0,40h,80h,40h
        db      0,WIN + 30h,WIN + 10h,WIN + 10h,0,WIN + 10h,WIN + 10h,WIN + 30h, 0,WIN + 30h,WIN + 20h,WIN + 20h,0,WIN + 20h,WIN + 20h,WIN + 30h
        db      0,0C0h,0,0C0h,0,40h,80h,40h, 0,80h,0,0C0h,0,40h,80h,0
        db      0,WIN + 30h,WIN + 20h,WIN + 20h,0,WIN + 20h,WIN + 20h,WIN + 30h, 0,WIN + 30h,WIN + 10h,WIN + 10h,0,WIN + 10h,WIN + 10h,WIN + 30h
        ENDM
        MACRO   NXMEN
MANT:   NXMENT
        ENDM
        MACRO   NXPREP
; PREP: IX = a ply's rows + 4 (+ 14h: Black's), A its kind, DE = the parent's 16 sums. Out: TEMP with what is no quiet move already done, DE = TEMP (or as
; it was), H the rows' first page, its bank in, C the row that comes, B the one that leaves.
PREP:   cp      3
        jr      c,.quiet
        cp      4
        jr      z,.castle
        cp      5                       ; (5: no man taken)
        jr      z,.queen
        ld      l,(ix + 2)              ; the man taken
        ld      h,(ix + 10)
        call    TAKE
        cp      3
        jr      z,.quiet
.queen: ld      l,(ix + 1)
        ld      h,(ix + 9)
        call    TAKE
        ld      l,(ix + 0)
        ld      h,(ix + 8)
        call    ADDR
        ld      bc,0
        ld      h,WIN + 10h
        jr      SEL
.castle: ld     l,(ix + 2)              ; the rook comes, the rook leaves, the king is a quiet move
        ld      h,(ix + 10)
        call    ADDR
        ld      l,(ix + 3)
        ld      h,(ix + 11)
        call    TAKE
.quiet: ld      c,(ix + 0)
        ld      b,(ix + 1)
        ld      h,(ix + 8)
; SEL: the bank of the group H of zone 1's second half, and H = C0h; the other three halves have their one bank in already (SPLIT 0). Clobbers A.
SEL:
!SPLIT: ld      a,0
        or      a
        ret     z
        ld      a,ZXRAM + NB1
        bit     5,h
        jr      z,.in
        ld      a,ZXRAM + NB2
        bit     4,h
        jr      z,.in
        ld      a,ZXRAM + NB3
.in:    SEGOUT
        ld      h,WIN
        ret

; TAKE: TEMP = the sums at DE less the row HL; DE = TEMP. ADDR: plus. Both keep the kind.
TAKE:   ex      af,af'
        call    SEL
        ld      bc,TEMP
.t:     ld      a,(de)
        sub     (hl)
        ld      (bc),a
        inc     e
        inc     h
        inc     c
        IF FUNR
        ld      a,(de)
        sub     (hl)
        ld      (bc),a
        inc     e
        inc     h
        inc     c
        ENDIF
        bit     4,c
        jr      z,.t
        jr      TSUMS
ADDR:   ex      af,af'
        call    SEL
        ld      bc,TEMP
.a:     ld      a,(de)
        add     a,(hl)
        ld      (bc),a
        inc     e
        inc     h
        inc     c
        IF FUNR
        ld      a,(de)
        add     a,(hl)
        ld      (bc),a
        inc     e
        inc     h
        inc     c
        ENDIF
        bit     4,c
        jr      z,.a
!TSUMS: ex      af,af'
        ld      de,TEMP
        ret
        ENDM
        MACRO   NXUSUAL
; USUAL: for a view that need not be made anew: the parent's sums, the loop for the last move's kind, the plies that wait. Clobbers A, DE, HL.
USUAL:  ld      a,(LEVEL)
        dec     a
        call    PLYA
        ld      (SUMS + 1),de
        ld      a,(NWAIT)
        ld      (WAITS + 1),a
        ld      a,(LASTR)
        ld      (KIND + 1),a
        ld      hl,QUIET
        cp      3
        jr      c,.k
        ld      hl,CAPT
        jr      z,.k
        ld      hl,RARE
.k:     ld      (LOOPGO + 1),hl
        ret
        ENDM
        MACRO   NXANEW
        IF FVKP
; ANEW: a view's 16 sums at DE, from the kept ones and the rows that have changed since; they are kept again
ANEW:   ld      a,(SPLIT + 1)
        or      a
        jr      nz,.split
        ld      b,10h
        ld      h,WIN + 30h
.sum:
!ANEWS: ld      l,0
        ld      a,(hl)
!ANEWC: call    RUNS
        set     4,h
        set     5,h
!ANEWH: ld      l,0
        ld      (hl),a
        ld      (de),a
        inc     e
        inc     h
        djnz    .sum
        ret
.split:
!KSD:   ld      a,0                     ; (this and the four below: DIFF)
        ld      h,WIN + 10h
        ld      c,0AFh                  ; XOR A: from nothing
        call    .pass
!KSE:   ld      a,0
        ld      h,WIN + 20h
        ld      c,1Ah                   ; LD A,(DE)
        call    .pass
        ld      h,WIN + 30h
        call    SEL
        ld      b,10h
.last:  ld      a,(de)
!KSS:   ld      l,0
        add     a,(hl)
!KSF:   call    RUNS
!KSH:   ld      l,0
        ld      (hl),a
        ld      (de),a
        inc     e
        inc     h
        djnz    .last
        ret
.pass:  ld      (.list + 1),a
        ld      a,c
        ld      (.first),a
        push    de
        call    SEL
        ld      b,10h
.first: ld      a,(de)
.list:  call    RUNS
        ld      (de),a
        inc     e
        inc     h
        djnz    .first
        pop     de
        ret
        ELSE
; ANEW: a view's 16 sums at DE from the lists: the queens, the pawns and the empty board, then the view's own first group, then the other side's;
; in zone 1's second half, where every group has its bank, one group after the other
ANEW:   ld      a,(VOFF + 1)
        or      a
        ld      hl,RUNS                 ; White's men: page D0h in his view, E0h in Black's
        ld      bc,RUN2
        jr      z,.w
        push    hl
        push    bc
        pop     hl
        pop     bc
.w:     ld      a,(SPLIT + 1)
        or      a
        jr      nz,.split
        ld      (.own + 1),hl
        ld      (.other + 1),bc
        ld      b,10h
        ld      h,WIN + 30h
.sum:   xor     a
!NQP:   call    RUNS
        res     5,h
.own:   call    0
        res     4,h
        set     5,h
.other: call    0
        set     4,h
        ld      (de),a
        inc     e
        inc     h
        djnz    .sum
        ret
.split: push    bc
        push    hl
        ld      bc,(NQP + 1)
        ld      a,0AFh                  ; XOR A: from nothing
        ld      h,WIN + 30h
        call    .pass
        pop     bc
        ld      h,WIN + 10h
        call    .more
        pop     bc
        ld      h,WIN + 20h
.more:  ld      a,1Ah                   ; LD A,(DE)
.pass:  ld      (.first),a
        ld      (.list + 1),bc
        push    de
        call    SEL
        ld      b,10h
.first: ld      a,(de)
.list:  call    0
        ld      (de),a
        inc     e
        inc     h
        djnz    .first
        pop     de
        ret
LISTW:  dw      RUNS                    ; the lists' ends
LISTB:  dw      RUN2
        ENDIF
        ENDM

; NETV: the usual entry (see above)
NETV:   ld      (TSPS),sp
        ld      sp,TSTK
        ld      a,l                     ; the level is the record's number: 16 bytes each, 1 at UNDO
        rlca
        rlca
        rlca
        rlca
        and     0Fh
        inc     a
        ld      (LEVEL),a
        ld      a,b
        or      a
        jr      z,.stand
        dec     a
        ld      (NWAIT),a
        push    hl
        push    bc
        call    KINGS
        pop     bc
        pop     hl
        ld      a,b
        cp      NROWS + 1
        jr      c,.few
        ld      b,NROWS                 ; more: both views anew; a change by the last move must be known still
        call    WHERE
        ld      hl,(CHANGE)
        ld      a,2                     ; (no record's mark)
        inc     l
        dec     l
        jr      nz,$ + 3
        ld      l,a
        inc     h
        dec     h
        jr      nz,$ + 3
        ld      h,a
        jr      .modes
.few:   call    WHERE
        ld      hl,(CHANGE)
        ld      a,h
        or      l
        jr      z,.value
.modes: call    MODES
        jr      .value
.stand: ld      a,MSTAND
        jr      .both
; NFROM: the value of the level A from the men on the board, whose sums are kept there
NFROM:  ld      (TSPS),sp
        ld      sp,TSTK
        ld      (LEVEL),a
        call    KINGS
        ld      a,MOWN
NETV.both:
        ld      (VIEWS + 1),a
        ld      (VIEWB + 1),a
NETV.value:
        exx
        ld      hl,0
        ld      d,h
        exx
        call    USUAL
        ld      c,10h
        ld      hl,VIEWB
        call    VIEW
        exx                             ; less Black's
        xor     a
        sub     l
        ld      l,a
        sbc     a,a
        sub     h
        ld      h,a
        ld      d,0
        exx
        ld      c,0
        ld      hl,VIEWS
        call    VIEW
        NBANK   NVBANK
        call    NCPUT
NVOUT:  ROWSOUT
        exx
        IF FCEL2
NVSP:   ld      sp,0                    ; (TSPS)
        ELSE
        ld      sp,(TSPS)
        ENDIF
        ret
; NCGO: from the key's code in bank 0 (A = bank 7, the small stack is in) to the table there (ncache.asm NCLOOK); its HL' comes back in HL
@NCGO:  SEGOUT
        call    NCLOOK
        jr      NVOUT

; VIEW: HL' += the products of the view C (0 White's, 10h Black's) of the asked ply; HL = its zone, its mode, its mask. Brings the sums of the plies
; that wait up to the parent's (none in a view made anew).
VIEW:   ld      a,(hl)
        ld      (.in + 1),a
        ld      a,c
        ld      (VOFF + 1),a
        add     a,LOW LASTR + 4
        ld      (ROW + 1),a
        inc     l
        ld      a,(hl)
        or      a
        jr      nz,.other
.in:    ld      a,0
        or      a
        jr      nz,.far
        NBANK   NB1
        ld      e,0
        call    HALF
        NBANK   NB2
        ld      e,20h
        jr      HALF
.far:   NBANK   NB3
        ld      e,0
        call    HALF
        ld      hl,(LOOPGO + 1)
        push    hl
        ld      hl,RARE
        ld      (LOOPGO + 1),hl
        ld      a,h                     ; (any number but 0)
        ld      (SPLIT + 1),a
        ld      e,20h
        call    HALF
        xor     a
        ld      (SPLIT + 1),a
        pop     hl
        ld      (LOOPGO + 1),hl
        ret
.other: ld      b,a
        ld      (hl),0
        inc     l
        rra
        jr      nc,.anew
        ld      a,LOW NULROW            ; its own sums, and no row
        ld      (ROW + 1),a
        push    hl
        ld      a,2
        ld      (KIND + 1),a
        ld      hl,QUIET
        ld      (LOOPGO + 1),hl
        ld      a,(LEVEL)
        call    PLYA
        ld      (SUMS + 1),de
        pop     hl
.anew:  ld      a,b
        and     80h
        ld      (WAITS + 1),a
        jr      z,.made
        ROWSOUT
        call    LISTM
.made:  call    .in
        jp      USUAL

; HALF: 16 sums of the view, E = 0 or 20h
HALF:   ld      a,e
!VOFF:  or      0
        ld      (PART + 1),a
!WAITS: ld      a,0
        or      a
        jr      z,.value
        jp      m,.anew
        call    STORE
        jr      .value
.anew:  ld      de,(SUMS + 1)
        call    PLYP.part
        call    ANEW
.value:
!SUMS:  ld      de,0
        ld      a,(PART + 1)
        or      e
        ld      e,a
!ROW:   ld      hl,LASTR
!LOOPGO: jp     0
; PLYA: DE = the sums of ply A, White's first 16; PLYP: of the part at hand. Clobber A, HL.
PLYP:   call    PLYA
.part:
!PART:  ld      a,0
        or      e
        ld      e,a
        ret
PLYA:   ld      e,0
        srl     a
        jr      nc,$ + 4
        ld      e,SLOT
        add     a,LOW PAGES
        ld      l,a
        ld      h,HIGH PAGES
        ld      d,(hl)
        ret
PAGES:  db      HIGH ZB2 + 1, HIGH ZB2 + 2, HIGH ZB2 + 3, HIGH ZB2 + 5, HIGH ZB2 + 6, HIGH ZB2 + 7, HIGH ZB2 + 9, HIGH ZB2 + 10
        ASSERT  LOW PAGES <= 0F8h

; STORE: the part at hand of the A plies before the asked one's, kept
STORE:  ld      b,a
        rrca
        rrca
        rrca
        neg                             ; - 20h x B
        ld      c,a
        ld      a,(VOFF + 1)
        ld      l,a
        cpl
        sub     3
        ld      (.kind + 2),a           ; the kind lies before the view's rows
        ld      a,l
        add     a,c
        add     a,LOW LASTR + 4
        ld      ixl,a
        ld      ixh,HIGH ROWS
        ld      a,(LEVEL)
        dec     a
        sub     b
        ld      c,a
.ply:   push    bc
        ld      a,c
        inc     a
        call    PLYP                    ; HL' = the child's sums
        push    de
        exx
        ex      (sp),hl                 ; (the total waits)
        IF FUNR
        ld      c,4
        ELSE
        ld      c,8
        ENDIF
        exx
        ld      a,c
        call    PLYP                    ; DE = the parent's
.kind:  ld      a,(ix - 4)
        call    PREP
        ld      l,b
.s:     ld      a,(de)
        sub     (hl)
        ld      l,c
        add     a,(hl)
        inc     e
        inc     h
        exx
        ld      (hl),a
        inc     l
        exx
        ld      a,(de)
        add     a,(hl)
        ld      l,b
        sub     (hl)
        inc     e
        inc     h
        exx
        ld      (hl),a
        inc     l
        IF FUNR                         ; the same pair once more: half the turns of the loop
        exx
        ld      a,(de)
        sub     (hl)
        ld      l,c
        add     a,(hl)
        inc     e
        inc     h
        exx
        ld      (hl),a
        inc     l
        exx
        ld      a,(de)
        add     a,(hl)
        ld      l,b
        sub     (hl)
        inc     e
        inc     h
        exx
        ld      (hl),a
        inc     l
        ENDIF
        dec     c
        exx
        IF FTUN
        jr      nz,.s
        ELSE
        jp      nz,.s
        ENDIF
        exx
        pop     hl
        exx
        ld      bc,20h
        add     ix,bc
        pop     bc
        inc     c
        djnz    .ply
        ret

; The loops: HL' += the products of 16 sums: those at DE, less the row that leaves (and the one taken), plus the row that comes. HL = the view's bytes
; in the asked ply's rows, D' = 0. Four products make a byte before they go into HL'. The sums 8 to 11 and 15 count the other way; every
; view gains the same 255 + XTOP by that, and the two views' cancel.
        MACRO   ENTRY N                 ; the sum in A, the N-th of the half
        ld      c,a
        ld      a,(bc)
        IF N = 15
        sub     e
        cpl
        add     a,XTOP + 1
        ELSEIF (N & 3) != 0
        add     a,e
        ENDIF
        IF N = 11
        cpl
        ENDIF
        ld      e,a
        IF (N & 3) = 3
        add     hl,de
        ENDIF
        ENDM
        MACRO   LOOP CAPTURE
.r = 0
        REPT    8
        ld      a,(de)
        IF CAPTURE
        sub     (ix + 0)
        inc     ixh
        ENDIF
        sub     (hl)
        ld      l,c
        add     a,(hl)
        inc     e
        inc     h
        exx
        IF .r = 0
        ld      b,HIGH PRODT
        ENDIF
        ENTRY   2 * .r
        exx
        ld      a,(de)
        IF CAPTURE
        sub     (ix + 0)
        inc     ixh
        ENDIF
        add     a,(hl)
        ld      l,b
        sub     (hl)
        inc     e
        inc     h
        exx
        ENTRY   2 * .r + 1
        exx
.r = .r + 1
        ENDR
        ret
        ENDM
        NXKING
        NXINIT
        jp      PRODS
XPROD:  XPRODS
        ASSERT  $ - XPROD = 47
RARE:   push    hl
        pop     ix
!KIND:  ld      a,0
        call    PREP
        ld      l,b
        jr      QUIET.go
QUIET:  ld      c,(hl)
        inc     l
        ld      b,(hl)
        set     3,l
        dec     l
        ld      h,(hl)
        ld      l,b
.go:    LOOP    0
CAPT:   ld      c,(hl)
        inc     l
        ld      b,(hl)
        inc     l
        ld      a,(hl)
        ld      ixl,a
        set     3,l
        ld      a,(hl)
        ld      ixh,a
        dec     l
        dec     l
        ld      h,(hl)
        ld      l,b
        LOOP    1
CODEND:
        DISPLAY "NETV ",/D,CODEND - NETV, " bytes, the rest in ovl.asm and ovn.asm"
        ENDMODULE
