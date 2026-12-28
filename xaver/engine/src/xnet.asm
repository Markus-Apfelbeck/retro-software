; xnet.asm - the network's value on the ZX Spectrum 128K, the MSX2 and the turbo R (MSX = 1): two views of 32 sums, made when a node asks for them.
;
; NETV makes the sums of the plies that no node has asked for yet, then the value of the last one in one pass over its two rows: a sum is
; the parent's, less the leaving row, plus the coming one, and goes straight into its table; it is not kept. So after a call every ply
; before the value's stands, the value's own does not: it counts as waiting until a child asks (then it is made and kept, STORE).
;
;   Rows:   12 men x 64 squares, 32 bytes each, turned round: sum k of every row is in page k, so H names the sum and L the row. Two rows of one man
;           (a quiet move) share H. Bank NBA holds sums 0-15, bank NBB 16-31: 16 pages from D000h for White N B R K, from E000h for Black
;           N B R K, from F000h for White Q, Black Q, White P, Black P. L = 40h x the man's place in his four + 8 x rank + file. So the bytes the
;           128K program's interrupt needs in every bank (FE80h-FE82h, FEFEh, FEFFh) belong to pawns on ranks 1 and 8: never read.
;   Tables: 16 a bank at C000h, one a sum: White's sum adds its entry, Black's takes it away.
;   Sums:   SUMS + 40h x ply: White's view 0-15, Black's 0-15, White's 16-31, Black's 16-31, page-aligned by four plies.
;   Moves:  MOVES + 8 x ply: a man and its 0x88 square for each man that changes: the one that comes, the one that leaves, the one taken (or
;           with castling the rook that comes and leaves). Man: 0-5 White P N B R Q K, 6-11 Black. The first byte also holds how many
;           change, in bits 4-7 (2-4; a null move is a byte 0): with a byte of its own for that, castling would reach into the next ply.
;   In:     A = the plies that wait (up to and with C's; 0 if C's own sums stand), C = the ply of the value. Out: HL, the value for White.
;
; Everything read or written while the rows' bank is at C000h lies in bank 2 (8000h-BFFFh); interrupts stay on, the stack is the small one in bank 5
; (macros.asm TSTKIN). MSX = 1: this code and the sums lie in a mapper segment in page 2, the rows' segments come into page 1 (4000h) over
; the engine's RAM. Meanwhile interrupts are off (ENG_ABORT and the ticks are in that RAM), for less than a frame at a time (BREATH). INIT gets the segments' numbers.
        DEVICE  NOSLOT64K
        IFNDEF  NBA
        DEFINE  NBA 4
        ENDIF
        IFNDEF  NBB
        DEFINE  NBB 6
        ENDIF
        IFNDEF  MSX
        DEFINE  MSX 0
        ENDIF
        IFNDEF  KEEP
        DEFINE  KEEP 0                  ; 1: the sums of the value's ply are kept (11 T a sum); 0: made once more if a child asks
        ENDIF
        IFNDEF  RECS
        DEFINE  RECS MSX                ; 1: the moves are read from Xaver's undo records (engine FNET), men by Xaver's piece codes; 0: from MOVES
        ENDIF
        IFNDEF  FASTC
        DEFINE  FASTC MSX               ; 1: captures have a loop of their own (312 bytes)
        ENDIF
        IF MSX
P1      EQU     2
TSTK    EQU     8F00h
TSPS    EQU     TSTK
WIN     EQU     40h
MOVES   EQU     5000h                   ; RECS: UNDO, the record of ply 1 (vars.asm); 16 bytes each: +7 the man taken, + RF from, to, flag, mover.
RF      EQU     0Ch
        ELSE                            ;   Bit 3 of the squares and bit 7 of from are the engine's marks (netev.asm)
WIN     EQU     0C0h
PORT    EQU     50h
BANKSH  EQU     7AF2h
TSPS    EQU     7AF9h
TSTK    EQU     7F00h
MOVES   EQU     9B00h                   ; 41 x 8
        ENDIF
SUMS    EQU     9000h                   ; 41 x 64 bytes
ROWS    EQU     9D00h                   ; 8 plies of 32 bytes, the value's ply always the last: +0 the kind (WHERE), then a byte for each man:
LASTR   EQU     ROWS + 0E0h             ;   +4 L in White's view, +0Ch H, +14h L in Black's, +1Ch H
SQL     EQU     9E00h                   ; by 0x88 square: 8 x rank + file; SQL + 80h: the same with the board upside down
MANT    EQU     9F00h                   ; by man: L's upper bits, + 10h: H; for Black's view + 20h: L, + 30h: H
TEMP    EQU     9F40h                   ; 16 sums on the way
BRDC    EQU     9F80h                   ; RECS: REFR's copy of the board, by 0x88 square
        ORG     8000h
        jp      NETV
        jp      INIT
        IF RECS
        jp      REFR
        jp      NETV1
START:  DS      32                      ; the sums of the empty board, from the network's file
        ENDIF

; The numbers of the segments are the mapper's to give (DOS2 hands out any), so on the MSX INIT writes them into the code: L names the place.
        MACRO   BANK N, L
        IF MSX
!L      EQU     $ + 1
        ld      a,N
        ELSE
        ld      a,PORT + N
        ld      (BANKSH),a
        ENDIF
        out     (0FDh),a
        ENDM
        MACRO   ROWSOUT L
        IF MSX
!L      EQU     $ + 1
        ld      a,P1
        out     (0FDh),a
        ei
        ELSE
        ld      a,PORT
        ld      (BANKSH),a
        out     (0FDh),a
        ENDIF
        ENDM
        MACRO   ROWSIN
        IF MSX
        di
        ENDIF
        ENDM

        MACRO   BREATH L                 ; MSX: a waiting interrupt is taken here, with the engine's RAM in page 1 (its ticks are counted there). So
        IF MSX                          ; interrupts are never off for a frame, whatever the number of plies: no tick is lost
!L      EQU     $ + 1
        ld      a,P1
        out     (0FDh),a
        ei
        nop
        di
        ENDIF
        ENDM

        MACRO   VIEW O                  ; 16 sums of the value's ply, the parent's at DE
        ld      hl,LASTR + O + 4
        call    VIEWGO
        ENDM
        MACRO   NEGATE                  ; the total
        IF KEEP
        push    iy
        pop     hl
        xor     a
        sub     l
        ld      l,a
        sbc     a,a
        sub     h
        ld      h,a
        push    hl
        pop     iy
        ELSE
        exx
        xor     a
        sub     l
        ld      l,a
        sbc     a,a
        sub     h
        ld      h,a
        exx
        ENDIF
        ENDM

NETV:   ld      (TSPS),sp
        ld      sp,TSTK
        ld      b,a
        or      a
        jr      z,.stand
        cp      9                       ; ROWS holds 8
        jr      nc,.many
.few:   ld      a,c
        push    bc
        IF KEEP
        call    PLYA
        ld      (CHILD),de
        ld      hl,-40h
        add     hl,de
        ld      (PARENT),hl             ; the parent's sums
        ELSE
        dec     a
        call    PLYA                    ; DE = the parent's sums
        ld      (PARENT),de
        ENDIF
        call    WHERE
        pop     bc
        ld      a,c
        sub     b
        ld      c,a                     ; C = the last ply whose sums stand
        dec     b                       ; B = the plies on the way
        IF RECS
        jp      .value
        ELSE
        jr      .value
        ENDIF
.many:  push    bc                      ; more: eight at a time are made and kept
        ld      a,c
        sub     b
        add     a,8
        ld      c,a
        ld      b,8
        call    WHERE
        pop     bc
        push    bc
        ld      a,c
        sub     b
        ld      c,a
        ld      b,8
        push    bc
        ROWSIN
        BANK    NBA, SGA1
        ld      e,0
        call    STORE
        BREATH SGP1
        BANK    NBB, SGB1
        pop     bc
        ld      e,20h
        call    STORE
        ROWSOUT SGP2
        pop     bc
        ld      a,b
        sub     8
        ld      b,a
        cp      9
        jr      nc,.many
        jr      .few
        IF RECS
; NETV1: the usual case, one ply waits: HL = its record
NETV1:  ld      (TSPS),sp
        ld      sp,TSTK
        push    hl
        pop     ix
        add     hl,hl                   ; four times the record's distance from the first: the parent's sums
        add     hl,hl
        ld      de,(SUMS - 4 * MOVES) & 0FFFFh
        add     hl,de
        ld      (PARENT),hl
        ld      de,LASTR
        ld      h,HIGH SQL
        ld      b,1
        call    WHERE.ply
        jr      NETV.value              ; (B = 0)
        ENDIF
NETV.stand:
        ld      a,c
        call    PLYA
        ld      (PARENT),de
        IF KEEP
        ld      (CHILD),de
        ENDIF
        ld      hl,LASTR
        call    NOMOVE
        ld      b,0
NETV.value:
        ROWSIN
        BANK    NBA, SGA2
        ld      a,b
        or      a
        jr      z,.a
        push    bc
        ld      e,0
        call    STORE
        pop     bc
.a:     ld      hl,QUIET                ; the loop for this kind of move
        ld      a,(LASTR)
        cp      3
        jr      c,.k
        IF FASTC
        ld      hl,CAPT
        jr      z,.k
        ENDIF
        ld      hl,RARE
.k:     ld      (VIEWGO + 1),hl
        IF KEEP
        ld      iy,0
        exx
        ld      de,(CHILD)
        ld      b,0
        ELSE
        exx
        ld      hl,0
        ld      d,h
        ENDIF
        exx
        push    bc
        ld      de,(PARENT)
        VIEW    0                       ; White's 0-15
        NEGATE
        ld      de,(PARENT)
        set     4,e
        VIEW    10h                     ; Black's 0-15
        BREATH SGP3
        BANK    NBB, SGB2
        pop     bc
        ld      a,b
        or      a
        jr      z,.b
        exx
        IF KEEP
        push    de
        ELSE
        push    hl
        ENDIF
        exx
        ld      e,20h
        call    STORE
        exx
        IF KEEP
        pop     de
        ld      b,0
        ELSE
        pop     hl
        ld      d,0
        ENDIF
        exx
.b:     ld      de,(PARENT)
        set     5,e
        set     4,e
        IF KEEP
        exx
        set     4,e                     ; (+ 30h; + 20h below)
        exx
        ENDIF
        VIEW    10h                     ; Black's 16-31
        NEGATE
        IF KEEP
        exx
        ld      a,e
        sub     20h
        ld      e,a
        exx
        ENDIF
        ld      de,(PARENT)
        set     5,e
        VIEW    0                       ; White's 16-31
        ROWSOUT SGP4
        IF KEEP
        push    iy
        pop     hl
        ELSE
        exx
        ENDIF
        ld      sp,(TSPS)
        ret

; PLYA: DE = the sums of ply A
PLYA:   rrca
        rrca
        ld      e,a
        and     3Fh
        add     a,HIGH SUMS
        ld      d,a
        ld      a,e
        and     0C0h
        ld      e,a
        ret

; NOMOVE: the ply at HL: one row comes and leaves
NOMOVE: ld      (hl),2
        ld      a,l
        add     a,4
        ld      l,a
        ld      de,0
        ld      bc,(WIN + 10h) * 101h
        ld      (hl),e
        inc     l
        ld      (hl),e
        set     4,l
        ld      (hl),e
        dec     l
        ld      (hl),e
        set     3,l
        ld      (hl),c
        inc     l
        ld      (hl),c
        res     4,l
        ld      (hl),c
        dec     l
        ld      (hl),c
        ret

; WHERE: the row addresses of the B plies up to ply C, from ROWS + 20h x (8 - B) on, so that ply C's stand at LASTR.
; The kind: 2 quiet move or none, 3 capture, 4 castling, 5 a pawn becomes a knight, a bishop or a rook, 6 the same with a capture (a queen: 2 or 3)
        MACRO   FETCH                   ; A = the next byte of the moves
        exx
        ld      a,(hl)
        inc     l
        exx
        ENDM
        MACRO   ROWL                    ; (DE) = L of the man C (+ 20h: Black's view) on the square HL (+ 80h)
        ld      a,(bc)
        add     a,(hl)
        ld      (de),a
        ENDM
        MACRO   ADDRESS                 ; the four bytes of the man C on the next square, E to the next man
        FETCH
        ld      l,a
        ADDRL
        ENDM
        MACRO   LEAVES                  ; RECS: the man C - 20h leaves (from); his pages are the coming man's
        ld      l,(ix + RF)
        res     7,l
        res     5,c
        ROWL
        set     5,c
        set     7,l
        set     4,e
        ROWL
        res     4,e
        inc     e
        ENDM
        MACRO   ADDRL                   ; the same on the square L; C += 20h
        ROWL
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
        ROWL
        res     4,e
        inc     e
        ENDM

        IF RECS
WHERE:  ld      a,c
        sub     b
        ld      l,a
        ld      h,0
        add     hl,hl
        add     hl,hl
        add     hl,hl
        add     hl,hl
        ld      de,MOVES
        add     hl,de
        push    hl
        pop     ix                      ; IX = the first ply's record
        ld      a,b                     ; - 20h x B
        rrca
        rrca
        rrca
        and     0E0h                    ; (B = 8: 0)
        neg
        ld      e,a
        ld      (STFROM),a
        ld      d,HIGH ROWS
        ld      h,HIGH SQL
.ply:   push    bc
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
        ld      c,(ix + RF + 3)
        ld      l,(ix + RF + 1)
        ADDRL
        LEAVES
        ld      a,(ix + 7)
        or      a
        jp      z,.next
.taken: ld      c,a
        ld      l,(ix + RF + 1)
.last:  call    .addr
.next:  pop     bc
        dec     b
        ret     z
        push    bc
        ld      bc,10h
        add     ix,bc
        pop     bc
        ld      a,e
        and     0E0h
        add     a,20h
        ld      e,a
        jp      .ply
.addr:  ADDRL
        ret
.odd:   ld      c,(ix + RF + 3)
        ld      l,(ix + RF + 1)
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
        ld      a,(ix + RF + 3)            ; the pawn taken: behind the square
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
        LEAVES
        ret
        ELSE
WHERE:  ld      a,c
        sub     b
        inc     a
        add     a,a
        add     a,a
        add     a,a
        exx
        ld      l,a
        ld      a,HIGH MOVES
        adc     a,0
        ld      h,a                     ; HL' = the moves
        exx
        ld      a,b                     ; - 20h x B
        rrca
        rrca
        rrca
        and     0E0h                    ; (B = 8: 0)
        neg
        ld      e,a
        ld      (STFROM),a
        ld      d,HIGH ROWS
        ld      h,HIGH SQL
.ply:   push    bc
        ld      b,HIGH MANT
        FETCH
        ld      c,a
        and     0F0h
        jr      z,.null
        rrca
        rrca
        rrca
        rrca
        ld      (de),a
        ld      ixl,a                   ; IXL = how many change
        set     2,e
        ld      a,c
        and     15
        ld      c,a
        ld      ixh,a
        ADDRESS
        FETCH
        ld      c,a
        cp      ixh
        jr      nz,.other
        FETCH                           ; the same man leaves: his H is known
        ld      l,a
        ROWL
        set     5,c
        set     7,l
        set     4,e
        ROWL
        res     4,e
        inc     e
.two:   ld      a,ixl
        cp      3
        jr      nc,.more
.next:  pop     bc
        dec     b
        ret     z
        exx                             ; the next ply
        dec     l
        ld      a,l
        and     0F8h
        add     a,8
        ld      l,a
        jr      nc,$ + 3
        inc     h
        exx
        ld      a,e
        and     0E0h
        add     a,20h
        ld      e,a
        jp      .ply
.null:  push    de
        ex      de,hl
        call    NOMOVE
        ld      h,HIGH SQL
        pop     de
        jr      .next
.more:  push    af
        call    .man
        pop     af
        cp      4
        call    z,.man
        jr      .next
.man:   FETCH
        ld      c,a
.addr:  ADDRESS
        ret
.other: call    .addr                   ; another man leaves than comes
        ld      a,e
        xor     6 XOR 0Dh
        ld      l,a
        ld      h,d
        ld      a,(hl)
        dec     l
        cp      (hl)
        jr      z,.page
        ld      a,l                     ; in another page: a pawn that becomes a knight, a bishop or a rook
        and     0E0h
        ld      l,a
        ld      a,(hl)
        add     a,3
        ld      (hl),a
.page:  ld      h,HIGH SQL
        jr      .two
        ENDIF

; PREP: IX = a ply's rows + 4 (+ 14h: Black's), A its kind (3 up), DE = the parent's 16 sums. Out: TEMP with what is no quiet move already done, DE = TEMP,
; H the rows' first page, C the row that comes, B the one that leaves.
PREP:   cp      4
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
        ret
.castle: ld     l,(ix + 2)              ; the rook comes, the rook leaves, the king is a quiet move
        ld      h,(ix + 10)
        call    ADDR
        ld      l,(ix + 3)
        ld      h,(ix + 11)
        call    TAKE
.quiet: ld      c,(ix + 0)
        ld      b,(ix + 1)
        ld      h,(ix + 8)
        ret

; TAKE: TEMP = the sums at DE less the row HL; DE = TEMP. ADDR: plus. Both keep the kind.
TAKE:   ex      af,af'
        ld      bc,TEMP
        REPT    16
        ld      a,(de)
        sub     (hl)
        ld      (bc),a
        inc     e
        inc     c
        inc     h
        ENDR
        ex      af,af'
        ld      de,TEMP
        ret
ADDR:   ld      bc,TEMP
.a:     ld      a,(de)
        add     a,(hl)
        ld      (bc),a
        inc     e
        inc     c
        inc     h
        bit     4,c
        jr      z,.a
        ld      de,TEMP
        ret

; STORE: the sums of the B plies after ply C (B' = the plies in ROWS before LASTR, or all eight), kept; E = 0 or 20h, the part.
STORE:  ld      a,(STFROM)
        add     a,4
        ld      ixl,a
        ld      ixh,HIGH ROWS
        ld      a,c
        ld      c,e
        call    PLYA
        ld      a,e
        add     a,c
        ld      e,a
        push    de                      ; HL' = the child's sums
        exx
        pop     hl
        ld      de,40h
        add     hl,de
        exx
.ply:   push    bc
        push    de
        ld      a,(ix - 4)              ; the kind
        call    .view
        pop     de
        set     4,e
        ld      bc,10h
        add     ix,bc
        push    de
        ld      a,(ix - 14h)
        call    .view
        pop     de
        ld      bc,10h
        add     ix,bc
        ld      a,e                     ; the next ply: + 40h - 10h
        add     a,30h
        ld      e,a
        jr      nc,$ + 3
        inc     d
        exx
        dec     l                       ; (at the page's end it has passed 0)
        ld      a,l
        add     a,21h
        ld      l,a
        jr      nc,$ + 3
        inc     h
        exx
        pop     bc
        djnz    .ply
        ret
.view:  cp      3
        jr      c,.q
        call    PREP
        jr      .go
.q:     call    PREP.quiet
.go:    ld      l,b
        REPT    8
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
        exx
        ENDR
        ret

; VIEWGO: HL' += the table entries of 16 sums: those at DE, less the row that leaves (and the one taken), plus the row that comes. HL = the
; view's bytes in LASTR's ply, D' = 0.
VIEWGO: jp      0                       ; (QUIET, CAPT or RARE)
        MACRO   ENTRY                   ; the sum in A
        IF KEEP
        ld      (de),a
        inc     e
        ld      l,a
        ld      c,(hl)
        add     iy,bc
        inc     h
        ELSE
        ld      c,a
        ld      a,(bc)
        ld      e,a
        add     hl,de
        inc     b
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
        IF KEEP
        ld      h,WIN
        ELSE
        ld      b,WIN
        ENDIF
        ENDIF
        ENTRY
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
        ENTRY
        exx
.r = .r + 1
        ENDR
        ret
        ENDM
RARE:   push    hl
        pop     ix
        ld      a,(LASTR)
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
        IF FASTC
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
        ENDIF
STFROM: db      0                       ; the low byte of the first ply's rows (WHERE)
PARENT: dw      0
CHILD:  dw      0
CODEND:
; INIT: the squares' and the men's tables
; INIT, once after loading. MSX: A, D = the segments of sums 0-15 and 16-31, E = page 1's own, that of the engine's RAM.
INIT:
        IF MSX
        ld      hl,SEGA
        call    .put
        ld      a,d
        call    .put
        ld      a,e
        call    .put
        ENDIF
        ld      hl,SQL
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
        ld      hl,MEN
        ld      de,MANT
        ld      bc,40h
        ldir
        ret
        IF MSX
.put:   ld      b,(hl)                  ; A into the places of a list
.p1:    inc     hl
        ld      c,(hl)
        inc     hl
        push    hl
        ld      h,(hl)
        ld      l,c
        ld      (hl),a
        pop     hl
        djnz    .p1
        inc     hl
        ret
SEGA:   db      (SEGB - $) / 2
        dw      SGA0, SGA1, SGA2
SEGB:   db      (SEGP - $) / 2
        dw      SGB0, SGB1, SGB2
SEGP:   db      (SEGE - $) / 2
        dw      SGP1, SGP2, SGP3, SGP4, SGP5
SEGE:
        ENDIF
        IF RECS
; by Xaver's piece codes: 1 P, 2 N, 3 K, 5 B, 6 R, 7 Q, + 8 for Black
MEN:    db      0,80h,0,0C0h,0,40h,80h,0, 0,0C0h,0,0C0h,0,40h,80h,40h
        db      0,WIN + 30h,WIN + 10h,WIN + 10h,0,WIN + 10h,WIN + 10h,WIN + 30h, 0,WIN + 30h,WIN + 20h,WIN + 20h,0,WIN + 20h,WIN + 20h,WIN + 30h
        db      0,0C0h,0,0C0h,0,40h,80h,40h, 0,80h,0,0C0h,0,40h,80h,0
        db      0,WIN + 30h,WIN + 20h,WIN + 20h,0,WIN + 20h,WIN + 20h,WIN + 30h, 0,WIN + 30h,WIN + 10h,WIN + 10h,0,WIN + 10h,WIN + 10h,WIN + 30h
; REFR: the sums of ply 0 from the board at BRDC
REFR:   ld      (TSPS),sp
        ld      sp,TSTK
        ld      hl,START
        ld      de,SUMS
        call    .both
        call    .both
!SGA0   EQU     $ + 1
        ld      a,NBA
        ld      c,0
        call    .half
!SGB0   EQU     $ + 1
        ld      a,NBB
        ld      c,20h
        call    .half
        ld      sp,(TSPS)
        ret
.both:  push    hl
        ld      bc,10h
        ldir
        pop     hl
        ld      c,10h
        ldir
        ret
.half:  ld      (.bank + 1),a
        ld      a,c
        ld      (.at + 1),a
        ld      de,BRDC
.sq:    ld      a,e
        and     8
        jr      nz,.none
        ld      a,(de)
        and     0Fh
        jr      z,.none
        push    de
        ld      c,a
        ld      a,e
        and     7Fh
        ld      l,a
        ld      h,HIGH SQL
        ld      b,HIGH MANT
        ld      a,(bc)
        add     a,(hl)
        ld      e,a
        set     4,c
        ld      a,(bc)
        ld      d,a                     ; DE = the row in White's view
        set     5,c
        ld      a,(bc)
        push    af
        res     4,c
        ld      a,(bc)
        set     7,l
        add     a,(hl)
        ld      l,a
        pop     af
        ld      h,a                     ; HL = the row in Black's view
        push    hl
        ex      de,hl
        di                              ; (off for one man at a time)
.bank:  ld      a,0
        out     (0FDh),a
.at:    ld      de,SUMS
        call    .add
        pop     hl
        call    .add
        ROWSOUT SGP5
        pop     de
.none:  inc     e
        jr      nz,.sq
        ret
.add:   ld      b,10h
.a1:    ld      a,(de)
        add     a,(hl)
        ld      (de),a
        inc     e
        inc     h
        djnz    .a1
        ret
        ELSE
MEN:    db      80h,0,40h,80h,0,0C0h, 0C0h,0,40h,80h,40h,0C0h, 0,0,0,0
        db      WIN + 30h,WIN + 10h,WIN + 10h,WIN + 10h,WIN + 30h,WIN + 10h, WIN + 30h,WIN + 20h,WIN + 20h,WIN + 20h,WIN + 30h,WIN + 20h, 0,0,0,0
        db      0C0h,0,40h,80h,40h,0C0h, 80h,0,40h,80h,0,0C0h, 0,0,0,0
        db      WIN + 30h,WIN + 20h,WIN + 20h,WIN + 20h,WIN + 30h,WIN + 20h, WIN + 30h,WIN + 10h,WIN + 10h,WIN + 10h,WIN + 30h,WIN + 10h, 0,0,0,0
        ENDIF
        DISPLAY "NETV ",/D,CODEND - NETV," bytes"
        SAVEBIN OUTNAME,8000h,$ - 8000h
