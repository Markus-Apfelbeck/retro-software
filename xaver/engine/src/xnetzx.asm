; xnetzx.asm - the network's value on the ZX Spectrum 128K (FNET 2, MACH 2): two views of NSUM sums, 32 or 16, made when a node asks for them.
;
; NETV makes the sums of the plies that no node has asked for yet, then the value of the last one in one pass over its two rows: a sum is
; the parent's, less the leaving row, plus the coming one, and goes straight into its table; it is not kept. So after a call every ply
; before the value's stands, the value's own does not: it counts as waiting until a child asks (then it is made and kept, STORE).
;
;   Rows:   12 men x 64 squares, turned round: sum k of every row is in page k, so H names the sum and L the row. Two rows of one man
;           (a quiet move) share H. Bank NBA holds sums 0-15, bank NBB (NSUM 32) 16-31: 16 pages from D000h for White N B R K, from E000h for
;           Black N B R K, from F000h for White Q, Black Q, White P, Black P. L = 40h x the man's place in his four + 8 x rank + file.
;           No pawn stands on ranks 1 and 8, and their bytes are used otherwise: FE80h-FE82h, FEFEh and FEFFh by the program's interrupt, as in
;           every bank; F084h, F184h .. FF84h are the sums of the empty board.
;   Tables: 16 a bank at C000h, one a sum: White's sum adds its entry, Black's takes it away.
;   Sums:   SLOT bytes a ply (White's view 0-15, Black's 0-15, then 16-31 the same), in the lower halves of the pages of piece codes 1-3, 5-7, 9-11,
;           13-15 in ZB2, the end-game values' place in the engine without a network. 32 sums: 24 slots; plies NTOP up to 40 share the last one
;           and are made from the board each time (NFAR; end games alone go so deep). 16 sums: 48 slots, one for every ply.
;   Moves:  Xaver's undo records at UNDO, 16 bytes each: +7 the man taken, + RF from, to, flag, mover. Bit 3 of the squares and bit 7 of from
;           are the engine's marks (netev.asm).
;   In:     A = the plies that wait (up to and with C's; 0 if C's own sums stand), C = the ply of the value. Out: HL, the value for White.
;
; What is read or written while the rows' bank is at C000h lies in bank 2 (8000h-BFFFh); interrupts stay on, the stack is the small one in bank 5
; (macros.asm TSTKIN). The squares' and the men's tables are read before, in bank 0, in places that a move's set-up uses too, so NINIT makes them
; at the start of every THINK.
        MODULE  NX
        ASSERT  NSUM = 32 || NSUM = 16
        ASSERT  MACH = 2 && FSTK && !FPST
        IFNDEF  NBA
        DEFINE  NBA 1 + 3 * CPC
        ENDIF
        IFNDEF  NBB
        DEFINE  NBB 3 + 2 * CPC
        ENDIF
        IFNDEF  FASTC
        DEFINE  FASTC 0                 ; 1: captures have a loop of their own (312 bytes)
        ENDIF
TEMP    EQU     OVLA2 + 0E0h            ; 16 sums on the way
WIN     EQU     HIGH @WIN
MOVES   EQU     UNDO
RF      EQU     MFROM - CASTL
SLOT    EQU     2 * NSUM
NSLOTS  EQU     12 * (128 / SLOT)
ROWS    EQU     ZB2 + 800h              ; 8 plies of 32 bytes, the value's ply always the last: +0 the kind (WHERE), then a byte for each man:
LASTR   EQU     ROWS + 0E0h             ;   +4 L in White's view, +0Ch H, +14h L in Black's, +1Ch H
SQL     EQU     INBUF                   ; by 0x88 square: 8 x rank + file; SQL + 80h: the same with the board upside down
NSTRT   EQU     @WIN + 3084h                  ; the sums of the empty board, a page apart
        IF NCACH                        ; (three bytes more for the code)
STFROM  EQU     TEMP - 3                ; the low byte of the first ply's rows (WHERE)
PARENT  EQU     TEMP - 2
        ENDIF
        ASSERT  OVLA2E <= TEMP - 3 * NCACH && (LOW TEMP & 1Fh) = 0
        ASSERT  LOW SQL = 0 && LOW MOVES = 0 && RF = 0Ch && MCAP = CASTL + 7

        MACRO   NBANK N
        ld      a,ZXRAM + N
        SEGOUT
        ENDM
        MACRO   ROWSOUT
        ld      a,ZXRAM
        SEGOUT
        ENDM
        MACRO   VIEW O                  ; 16 sums of the value's ply, the parent's at DE
        ld      hl,LASTR + O + 4
        call    VIEWGO
        ENDM
        MACRO   NEGATE                  ; the total
        exx
        xor     a
        sub     l
        ld      l,a
        sbc     a,a
        sub     h
        ld      h,a
        exx
        ENDM

        MACRO   ROWL                    ; (DE) = L of the man C (+ 20h: Black's view) on the square HL (+ 80h)
        ld      a,(bc)
        add     a,(hl)
        ld      (de),a
        ENDM
        MACRO   LEAVES                  ; the man C - 20h leaves (from); his pages are the coming man's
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

; WHERE: the row addresses of the B plies up to ply C, from ROWS + 20h x (8 - B) on, so that ply C's stand at LASTR.
; The kind: 2 quiet move or none, 3 capture, 4 castling, 5 a pawn becomes a knight, a bishop or a rook, 6 the same with a capture (a queen: 2 or 3)
        MACRO   NXWHERE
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
!WHPLY:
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

        ENDM
        MACRO   NXMOVE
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

; NINIT: the squares' and the men's tables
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
        ret
        ENDM
        MACRO   NXMEN
; by Xaver's piece codes: 1 P, 2 N, 3 K, 5 B, 6 R, 7 Q, + 8 for Black
MANT:   db      0,80h,0,0C0h,0,40h,80h,0, 0,0C0h,0,0C0h,0,40h,80h,40h
        db      0,WIN + 30h,WIN + 10h,WIN + 10h,0,WIN + 10h,WIN + 10h,WIN + 30h, 0,WIN + 30h,WIN + 20h,WIN + 20h,0,WIN + 20h,WIN + 20h,WIN + 30h
        db      0,0C0h,0,0C0h,0,40h,80h,40h, 0,80h,0,0C0h,0,40h,80h,0
        db      0,WIN + 30h,WIN + 20h,WIN + 20h,0,WIN + 20h,WIN + 20h,WIN + 30h, 0,WIN + 30h,WIN + 10h,WIN + 10h,0,WIN + 10h,WIN + 10h,WIN + 30h
        ENDM
        MACRO   NXPREP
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
!PREPQ:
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
        ENDM
        MACRO   NXREFR
; NREFR: the sums of slot A from the board on BRD
NREFR:  ld      (TSPS),sp
        ld      sp,TSTK
        call    PLYA
        IF NSUM = 32
        push    de
        ld      a,ZXRAM + NBA
        call    .half
        pop     de
        set     5,e
        ld      a,ZXRAM + NBB
        call    .half
        ELSE
        ld      a,ZXRAM + NBA
        call    .half
        ENDIF
        ld      sp,(TSPS)
        ret
.half:  ld      (.bank + 1),a
        ld      (.at + 1),de
        SEGOUT
        ld      hl,NSTRT                ; the empty board's sums, for both views
.e:     ld      a,(hl)
        ld      (de),a
        set     4,e
        ld      (de),a
        res     4,e
        inc     e
        inc     h
        IF CPC
        jp      p,.e                    ; (to 7FFFh)
        ELSE
        jr      nz,.e
        ENDIF
        ROWSOUT
        ld      de,BRD
.sq:    ld      a,(de)
        and     0Fh
        jr      z,.none                 ; (the bytes off the board are 80h)
        push    de
        ld      c,a
        ld      l,e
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
.bank:  ld      a,0
        SEGOUT
.at:    ld      de,0
        call    .add
        pop     hl
        call    .add
        ROWSOUT
        pop     de
.none:  inc     e
        jp      p,.sq
        ret
.add:   ld      b,10h
.a1:    ld      a,(de)
        add     a,(hl)
        ld      (de),a
        inc     e
        inc     h
        djnz    .a1
        ret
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
        dec     a
        call    PLYA                    ; DE = the parent's sums
        ld      (PARENT),de
        call    WHERE
        pop     bc
        ld      a,c
        sub     b
        ld      c,a                     ; C = the last ply whose sums stand
        dec     b                       ; B = the plies on the way
        jr      .value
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
        IF NSUM = 32
        push    bc
        NBANK   NBA
        ld      e,0
        call    STORE
        NBANK   NBB
        pop     bc
        ld      e,20h
        call    STORE
        ELSE
        NBANK   NBA
        call    STORE
        ENDIF
        ROWSOUT
        pop     bc
        ld      a,b
        sub     8
        ld      b,a
        cp      9
        jr      nc,.many
        jr      .few
; NETV1: the usual case, one ply waits: HL = its record
NETV1:  ld      (TSPS),sp
        ld      sp,TSTK
        push    hl
        pop     ix
        ld      a,l                     ; the parent's ply is the record's number: 16 bytes each from UNDO on
        xor     h
        and     0F0h
        xor     h
        rlca
        rlca
        rlca
        rlca
        call    PLYA
        ld      (PARENT),de
        ld      de,LASTR
        ld      h,HIGH SQL
        ld      b,1
        call    WHPLY
        jr      NETV.value              ; (B = 0)
NETV.stand:
        ld      a,c
        call    PLYA
        ld      (PARENT),de
        ld      hl,LASTR
        call    NOMOVE
        ld      b,0
NETV.value:
        NBANK   NBA
        ld      a,b
        or      a
        jr      z,.a
        push    bc
        IF NSUM = 32
        ld      e,0
        ENDIF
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
        exx
        ld      hl,0
        ld      d,h
        exx
        IF NSUM = 32
        push    bc
        ld      de,(PARENT)
        VIEW    0                       ; White's 0-15
        NEGATE
        ld      de,(PARENT)
        set     4,e
        VIEW    10h                     ; Black's 0-15
        NBANK   NBB
        pop     bc
        ld      a,b
        or      a
        jr      z,.b
        exx
        push    hl
        exx
        ld      e,20h
        call    STORE
        exx
        pop     hl
        ld      d,0
        exx
.b:     ld      de,(PARENT)
        set     5,e
        set     4,e
        VIEW    10h                     ; Black's 16-31
        NEGATE
        ld      de,(PARENT)
        set     5,e
        ELSE
        ld      de,(PARENT)
        set     4,e
        VIEW    10h                     ; Black's
        NEGATE
        ld      de,(PARENT)
        ENDIF
        VIEW    0                       ; White's (16-31 of 32)
        IF NCACH
        NBANK   NVBANK
        call    NCPUT
        ENDIF
NVOUT:  ROWSOUT
        exx
        ld      sp,(TSPS)
        ret
        IF NCACH
; NCGO: from the key's code in bank 0 (A = bank 7, the small stack is in) to the table there (ncache.asm NCLOOK); its HL' comes back in HL
@NCGO:  SEGOUT
        call    NCLOOK
        jr      NVOUT
        ENDIF

; PLYA: DE = the sums of ply A. Clobbers A, HL.
PLYA:   ld      l,a
        and     128 / SLOT - 1
        rrca
        rrca
        IF NSUM = 16
        rrca
        ENDIF
        ld      e,a
        ld      a,l
        srl     a
        IF NSUM = 16
        srl     a
        ENDIF
        add     a,LOW PAGES
        ld      l,a
        ld      h,HIGH PAGES
        ld      d,(hl)
        ret

; STORE: the sums of the B plies after ply C (B' = the plies in ROWS before LASTR, or all eight), kept; E = 0 or 20h, the part (NSUM 32).
STORE:  ld      a,(STFROM)
        add     a,4
        ld      ixl,a
        ld      ixh,HIGH ROWS
        IF NSUM = 32
        ld      a,e
        ld      (.p1 + 1),a
        ld      (.p2 + 1),a
        ENDIF
.ply:   push    bc
        ld      a,c
        inc     a
        call    PLYA                    ; HL' = the child's sums
        IF NSUM = 32
        ld      a,e
.p1:    or      0
        ld      e,a
        ENDIF
        push    de
        exx
        pop     hl
        exx
        ld      a,c
        call    PLYA                    ; DE = the parent's
        IF NSUM = 32
        ld      a,e
.p2:    or      0
        ld      e,a
        ENDIF
        push    de
        ld      a,(ix - 4)              ; the kind
        call    .view
        pop     de
        set     4,e
        ld      bc,10h
        add     ix,bc
        ld      a,(ix - 14h)
        call    .view
        ld      bc,10h
        add     ix,bc
        pop     bc
        inc     c
        djnz    .ply
        ret
.view:  cp      3
        jr      c,.q
        call    PREP
        jr      .go
.q:     call    PREPQ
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
        ld      c,a
        ld      a,(bc)
        ld      e,a
        add     hl,de
        inc     b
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
        ld      b,WIN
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
        IF !NCACH
STFROM: db      0                       ; the low byte of the first ply's rows (WHERE)
PARENT: dw      0
        ENDIF
        IF CPC
; SEGSW: the RAM configuration A (C0h: the first 64 KB; C4h-C7h: that bank at 4000h) to the gate array, whose port 7Fxxh needs B. Keeps all.
@SEGSW: push    bc
        ld      b,7Fh
        out     (c),a
        pop     bc
        ret
        ENDIF
        IF LOW $ > 100h - 12
        ALIGN   256
        ENDIF
PAGES:  db      HIGH ZB2 + 1, HIGH ZB2 + 2, HIGH ZB2 + 3, HIGH ZB2 + 5, HIGH ZB2 + 6, HIGH ZB2 + 7
        db      HIGH ZB2 + 9, HIGH ZB2 + 10, HIGH ZB2 + 11, HIGH ZB2 + 13, HIGH ZB2 + 14, HIGH ZB2 + 15
CODEND:

        DISPLAY "NETV ",/D,CODEND - NETV, " bytes, the rest in ovl.asm"
        ENDMODULE
