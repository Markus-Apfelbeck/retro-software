;==============================================================================
; CalcSim Chess MSX: INIT1, the tables that depend only on the build (2026.2: 432 bytes of code room won)
;
; Why this file is assembled where it is: with the null move ported, the main code window
; 0100h-2FFFh was full to the last byte. About 500 bytes of it
; ran exactly once per load, at the first INITT. The Zobrist key bytes 2 and 3
; (ZB2, 3000h-3FFFh) occupy the upper halves (80h-FFh) of the pages of piece
; codes 1-3, 5-7, 9-11 and 13-15, and they are written at run time by ZINIT,
; so in the program file those halves were zeros. The build-once code now
; sits there instead: it runs, builds DIRT, VT/VT2, LMRT, CRM and ATK, and
; finally jumps to ZINIT, which overwrites it with the keys. The same trick
; was common on 8-bit machines, where initialisation code was routinely
; placed in buffers that the program itself would claim afterwards.
;
; Rules this layout depends on:
;   - nothing here may run after ZINIT (I1DONE guards INITT);
;   - each chunk fits its 128-byte half (ASSERTed below);
;   - the lower halves of the same pages are VT2 (FTP), which VTINIT writes
;     while running from the upper halves: separate bytes, no overlap;
;   - only the pages inside the program file (up to 3CFFh) can carry code.
;==============================================================================

        MACRO   OVNTAB                  ; (VTINIT's list for FNOV)
        DW      OVN1E - OVN1S, OVN1S, ZB2 + 0D00h, OVN2E - OVN2S, OVN2S, ZB2 + 0E80h, OVN3E - OVN3S, OVN3S, ZB2 + 100h
        DW      OVN4E - OVN4S, OVN4S, ZB2 + 200h, OVN5E - OVN5S, OVN5S, ZB2 + 300h, OVN6E - OVN6S, OVN6S, ZB2 + 900h
        DW      OVN7E - OVN7S, OVN7S, ZB2 + 0A00h
        IF FNET = 2
        DW      OVN8E - OVN8S, OVN8S, ZB2 + 0B00h, OVN9E - OVN9S, OVN9S, ZB2 + 800h, OVN10E - OVN10S, OVN10S, ZB2 + 880h
        IF NCACH
        DW      OVN11E - OVN11S, OVN11S, OVL0FREE, OVN12E - OVN12S, OVN12S, OVLCPE
        IF NZONES = 2 && !FLATE
        DW      OVN13E - OVN13S, OVN13S, CODEEND
        ENDIF
        ENDIF
        ENDIF
        ENDM
        IF N48
; The 48K's network has its rows in those pages, so there the chunks lie end to end in the move stack, which nothing uses before the first
; search; the program loads them there.
N48B    EQU     MVSTK
        MACRO   I1CHUNK page
        ORG     N48B + (page << 7)
        ENDM
        MACRO   I1END page
        ASSERT  $ <= N48B + (page << 7) + 80h, "INIT1 chunk overflows its 128 bytes"
        ENDM
        ELSE
        MACRO   I1CHUNK page
        ORG     ZB2 + (page << 8) + 80h
        ENDM
        MACRO   I1END page
        ASSERT  $ <= ZB2 + (page << 8) + 100h, "INIT1 chunk overflows its upper half"
        ENDM
        ENDIF

; ---- piece page 1: the order of the work ----
        I1CHUNK 1
;------------------------------------------------------------------------------
; INIT1: build every table that depends only on the build, once per load.
;
; The order matters: VTINIT clears 6000h-6FFFh whole, so CRM (6400h) and ATK
; (6800h) come after it; ATKINI reads DIRT; ZINIT goes last because it
; overwrites this code.
;
; In:       -
; Out:      DIRT, VT, VT2, PHW, LMRT, CRM, ATK, ZB2 built; I1DONE = 1.
; Clobbers: A, BC, DE, HL, AF', flags.
;------------------------------------------------------------------------------
INIT1:  call    DIRINI
        IF FPPK
        call    PPCP                    ; ppk.asm to PKRT, before VTINIT overwrites it
        ENDIF
        IF FOVL
        call    OVLCP                   ; FOVL: the PST sources to where VTINIT reads them, the code to OVLU (ovl.asm)
        ENDIF
        call    VTINIT
        IF FLMR
        call    LMRINI                  ; the LMR table at 7F00h
        ENDIF
        call    CRMINI
        call    ATKINI
        IF FSEE
        ld      hl,SEEVAL               ; SEE's values into SLT's free right half
        ld      de,SEEVS
        ld      bc,8
        ldir
        ENDIF
        IF FCOLD && !N48Z               ; (N48Z: the tape puts it there)
        call    COLDCP                  ; the cold code to 4C00h, before ZINIT overwrites it
        ENDIF
        ld      a,1
        ld      (I1DONE),a
        jp      ZINIT                   ; B2: the key tables (and the end of this code)

;------------------------------------------------------------------------------
; DIRINI: DIRT[a - b + 77h] = the step that leads from square b towards
; square a, for every a on a rank, file or diagonal through b; 0 otherwise.
; (From CalcSim Chess Poly-88's INITT; ILLEG and CHKQ walk their lines with it.)
;------------------------------------------------------------------------------
DIRINI:
        ld      hl,DIRT
        ld      de,DIRT+1
        ld      bc,255
        ld      (hl),0
        ldir
        ld      de,DIRS
        ld      c,8                     ; eight directions
.dir:   ld      a,(de)
        ld      b,a                     ; B = the step
        ld      l,77h                   ; the centre of DIRT
        ld      h,DIRTH
        ld      a,7                     ; at most seven steps on a board
.step:  ex      af,af'
        ld      a,l
        add     a,b
        ld      l,a
        ld      (hl),b
        ex      af,af'
        dec     a
        jr      nz,.step
        inc     de
        dec     c
        jr      nz,.dir
        ret

;------------------------------------------------------------------------------
; CRMINI: the castling-right masks: CRM[sq] = the rights kept when a move
; leaves or enters sq (0FFh, or CRTAB's mask on a1, e1, h1, a8, e8, h8).
;------------------------------------------------------------------------------
CRMINI:
        ld      hl,CRMH << 8            ; castling-right masks: 0FFh, and the
        ld      de,(CRMH << 8) + 1      ; AND mask of CRTAB on its six squares
        ld      bc,255
        ld      (hl),0FFh
        ldir
        ld      de,CRTAB
        ld      h,CRMH
.crm:   ld      a,(de)
        cp      0FFh
        jr      z,.crx
        ld      l,a
        inc     de
        ld      a,(de)
        ld      (hl),a
        inc     de
        jr      .crm
.crx:   ret
; ---- castling rights lost when a move touches a square: square, AND mask ----
CRTAB:  DB 00h, 0FDh, 04h, 0FCh, 07h, 0FEh      ; a1, e1, h1
        DB 70h, 0F7h, 74h, 0F3h, 77h, 0FBh      ; a8, e8, h8
        DB 0FFh

        I1END 1

; ---- piece page 2: the value tables ----
        I1CHUNK 2
;------------------------------------------------------------------------------
; VTINIT: the value tables. Page VTH+code holds, for every square sq of piece
; code (1-15), the piece's material + PST value in white's view: low byte at
; [sq], high byte at [sq+8] (the 0x88 right half). Black's values are negated,
; so MAKE adds and subtracts them without a colour test. Kings are 0 (EVAL adds
; the king tables, which switch with the game phase). With FTP a second
; pass writes the end-game set's tables (PSTIX2) into the lower halves of the
; pages VT2H+code (ZB2's; ZINIT, which runs after, writes only their upper
; halves), kings 0 there too, and PHW gets the phase weights.
;------------------------------------------------------------------------------
VTINIT:
        IF N48
        ld      hl,PHWT                 ; the phase weights, then XTAB from the 48 products between a clipped sum's ends (netfile48.py)
        ld      de,PHW
        ld      bc,8
        ldir
        IF N48M
        ld      a,0C3h                  ; what never changes in the men's code (xnet48.asm REFV)
        ld      (NX.RUNE1),a
        ld      a,HIGH NX.RUNS
        ld      (NX.RUNE1 + 2),a
        ld      a,0C9h
        ld      (NX.RUNE2),a
        ENDIF
        ld      hl,NX.XTAB
        ld      b,NX.OFFSET + 1
        xor     a
.x1:    ld      (hl),a
        inc     l
        djnz    .x1
        ld      de,XPROD
        ld      b,47
.x2:    ld      a,(de)
        ld      (hl),a
        inc     de
        inc     l
        djnz    .x2
        ld      a,XTOP
.x3:    ld      (hl),a
        inc     l
        jr      nz,.x3
        ret
XPROD:  XPRODS
        ASSERT  $ - XPROD = 47
        ELSE
        ld      hl,VT
        ld      de,VT+1
        ld      bc,1000h-1
        ld      (hl),0
        ldir
        IF FNOV
        ld      hl,PHWT                 ; FNOV: no value tables; the code that takes their place
        ld      de,PHW
        ld      bc,8
        ldir
        ld      hl,OVNT
        ld      a,OVNN
.nv:    ex      af,af'
        ld      c,(hl)
        inc     hl
        ld      b,(hl)
        inc     hl
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        inc     hl
        ld      a,(hl)
        inc     hl
        push    hl
        ld      h,(hl)
        ld      l,a
        ldir
        pop     hl
        inc     hl
        ex      af,af'
        dec     a
        jr      nz,.nv
        IF FKBN && FSTL && NCACH
        ld      hl,NC7X                 ; bank 7's parts (ncache.asm), a byte at a time: both banks lie at C000h
.part:  call    .get
        ret     z
        ld      b,a
        call    .get
        ld      e,a
        call    .get
        ld      d,a
.far:   call    .get
        ld      (de),a
        inc     de
        djnz    .far
        jr      .part
.get:   ld      a,ZXRAM + NVBANK
        SEGOUT
        ld      c,(hl)
        inc     hl
        ld      a,ZXRAM
        SEGOUT
        ld      a,c
        or      a
        ENDIF
        ret
; how long, to where, from where
        IF NZONES = 1
OVNT:   OVNTAB
OVNN    EQU     ($ - OVNT) / 6
        ELSE
OVNN    EQU     13 - FLATE                    ; (the list is in ovn.asm)
        ENDIF
        ELSE
        ld      a,VTH                   ; the middle-game set (or the only one)
        ld      hl,PSTIX
        IF FTP
        call    VTSET
        ld      hl,PHWT                 ; FTP: the phase weights
        ld      de,PHW
        ld      bc,8
        ldir
        ld      a,VT2H                  ; the end-game set
        ld      hl,PSTIX2
        ENDIF
; VTSET: one set: A = the pages' base, HL = its index (PSTIX layout). Every
; piece code 1-3, 5-7, 9-11, 13-15 (codes AND 3 = 0 have no piece: 0, 4, 8, 12,
; whose VT pages hold CRM and ATK), every square; kings get 0 (PSQV).
VTSET:  ld      (VTPB),a
        ld      (VTPIX),hl
        ld      c,1                     ; C = piece code
.code:  ld      a,c
        and     3
        jr      z,.skip                 ; codes 0, 4, 8, 12: no piece
        ld      b,0                     ; B = square
.sq:    ld      a,b
        and     88h
        jr      nz,.next
        push    bc
        ld      a,c
        call    PSQV                    ; DE = value, owner's view
        pop     bc
        bit     3,c
        jr      z,.white
        xor     a                       ; black: negate
        sub     e
        ld      e,a
        sbc     a,a
        sub     d
        ld      d,a
.white: ld      a,(VTPB)
        add     a,c
        ld      h,a
        ld      l,b
        ld      (hl),e
        set     3,l
        ld      (hl),d
.next:  inc     b
        ld      a,b
        cp      78h
        jr      nz,.sq
.skip:  inc     c
        ld      a,c
        cp      16
        jr      nz,.code
        ret
        ENDIF
        ENDIF

        I1END 2

; ---- piece page 3: PSQV and the LMR table ----
        I1CHUNK 3
;------------------------------------------------------------------------------
; PSQV: DE = material + PST value of piece A on square B, the owner's view.
; Kings give 0 (with FKEV their KPST value). (Used only to build the value tables.)
;------------------------------------------------------------------------------
        IF !N48
PSQV:   ld      d,a
        and     7
        IF !FKEV                        ; (FKEV: a king takes its KPST value through PSTIX's entry 3)
        cp      3
        jr      z,.king
        ENDIF
        add     a,a
        add     a,a
        ld      hl,(VTPIX)              ; (PSTIX, or PSTIX2 for FTP's end-game set)
        add     a,l
        ld      l,a                     ; HL = PSTIX + 4 x type (one 32-byte block)
        ld      a,d
        and     8
        ld      a,b
        jr      z,.own
        xor     70h                     ; black: mirror the rank
.own:   add     a,(hl)                  ; + the table's column offset
        inc     hl
        ld      e,(hl)                  ; E = the table's page
        inc     hl
        push    hl
        ld      l,a
        ld      h,e
        ld      a,(hl)                  ; A = the PST byte (signed)
        pop     hl
        ld      e,(hl)
        inc     hl
        ld      d,(hl)                  ; DE = material
        ld      h,a
        add     a,e
        ld      e,a
        ld      a,d
        adc     a,0
        ld      d,a
        ld      a,h
        or      a
        ret     p
        dec     d                       ; sign extension of a negative byte
        ret
        IF !FKEV
.king:  ld      de,0
        ret
        ENDIF
        ENDIF

;------------------------------------------------------------------------------
; LMRINI: the late-move-reduction table (FLMR).
; FLMR (FLMRT): LMRT[d][m] = floor(0.75 + ln d x ln m / 2.5) (CalcSim Chess C64's formula),
; d = min(DEPTH, 7) the row, m = min(the move's number among the legal ones, 31) the column; one page at LMRT
; (7F00h), made here once per load (256 bytes and an ALIGN 256 less in the program). Each row is a step
; function of m with values 0-3; LMRTT holds, per row, the first m with a value of at least 1, 2 and 3 (32:
; never). Checked against the former 256-byte table (every entry equal).
;------------------------------------------------------------------------------
        IF FTUN
LMRTT:  FITLMR                          ; (fitted.asm; with N48Z row 7's place is row 0's, which nothing else reads: the page's last 32 bytes are the program's)
        ELSEIF N48Z
LMRTT:  DB 2, 5, 19,  32, 32, 32,  3, 32, 32,  2, 18, 32,  2, 10, 32,  2, 7, 32,  2, 6, 24
        ELSE
LMRTT:  DB 32, 32, 32,  32, 32, 32,  3, 32, 32,  2, 18, 32,  2, 10, 32,  2, 7, 32,  2, 6, 24,  2, 5, 19
        ENDIF
; LMRINI: build the late-move-reduction table LMRT from the thresholds LMRTT
; (the counts above).
LMRINI: ld      hl,LMRT
        ld      de,LMRTT
.row:   ld      c,0                     ; C = m
.col:   ld      b,0                     ; B = the value: how many thresholds m reaches
        ex      de,hl
        ld      a,c
        cp      (hl)
        jr      c,.n1
        inc     b
.n1:    inc     hl
        cp      (hl)
        jr      c,.n2
        inc     b
.n2:    inc     hl
        cp      (hl)
        jr      c,.n3
        inc     b
.n3:    dec     hl
        dec     hl
        ex      de,hl
        ld      (hl),b
        inc     l
        inc     c
        ld      a,c
        cp      32
        jr      nz,.col
        inc     de                      ; the next row's thresholds
        inc     de
        inc     de
        ld      a,l
        IF N48Z
        cp      7 * 32
        ELSE
        or      a
        ENDIF
        jr      nz,.row                 ; 8 rows of 32: L wraps to 0 after the last
        ret
        I1END 3

; ---- piece page 5: CHKQ's attack table ----
        I1CHUNK 5
;------------------------------------------------------------------------------
; ATKINI: the attack-vector table for CHKQ (after DIRT and VTINIT). ATK[d + 77h]
; for d = (square of a piece) - (square of a king) holds the bits of the piece
; codes that attack the king from there with the line empty: 01h white pawn,
; 02h knight, 04h king, 08h black pawn, 10h bishop, 20h rook, 40h queen. The
; bit of each code is at ATK[0F0h + code] (PBITS).
;------------------------------------------------------------------------------
ATKINI: ld      hl,ATKH << 8
        ld      de,(ATKH << 8) + 1
        ld      bc,255
        ld      (hl),0
        ldir
        ld      de,DIRT                 ; sliders: every line square
        ld      h,ATKH
.sl:    ld      a,(de)
        or      a
        jr      z,.sl3
        ld      b,60h                   ; rook and queen on a rank or file
        cp      1
        jr      z,.sl2
        cp      0FFh
        jr      z,.sl2
        cp      10h
        jr      z,.sl2
        cp      0F0h
        jr      z,.sl2
        ld      b,50h                   ; bishop and queen on a diagonal
.sl2:   ld      l,e
        ld      (hl),b
.sl3:   inc     e
        jr      nz,.sl
        ld      de,KNOFF                ; knights
        ld      b,02h
        call    .vec
        ld      de,DIRS                 ; kings
        ld      b,04h
        call    .vec
        ld      l,77h - 0Fh             ; a white pawn attacks K from K - 0Fh, K - 11h
        set     0,(hl)
        ld      l,77h - 11h
        set     0,(hl)
        ld      l,77h + 0Fh             ; a black pawn from K + 0Fh, K + 11h
        set     3,(hl)
        ld      l,77h + 11h
        set     3,(hl)
        ld      hl,PBITS
        ld      de,(ATKH << 8) + 0F0h
        ld      bc,16
        ldir
        ret
.vec:   ld      a,(de)                  ; OR B in at 77h + each step (0-terminated)
        or      a
        ret     z
        add     a,77h
        ld      l,a
        ld      a,(hl)
        or      b
        ld      (hl),a
        inc     de
        jr      .vec

; ---- the bit of each piece code in the CHKQ attack table (ATKINI) ----
PBITS:  DB 0, 01h, 02h, 04h, 0, 10h, 20h, 40h           ; -, P, N, K, -, B, R, Q
        DB 0, 08h, 02h, 04h, 0, 10h, 20h, 40h           ;    black (pawn 08h)

        I1END 5

; ---- piece page 6: the PST index tables (32-byte blocks: L stays in one) ----
        I1CHUNK 6
        ALIGN 32
        IF !N48
PSTIX:  DB 0, 0, 0, 0                           ; -
        DB 00h, PSTH, LOW VALP, HIGH VALP       ; 1 pawn
        DB 08h, PSTH, LOW VALN, HIGH VALN       ; 2 knight
        DB 08h, KPSTH, 0, 0                     ; 3 king (EVAL adds it; with FKEV the value pages hold it)
        DB 0, 0, 0, 0                           ; -
        DB 80h, PSTH, LOW VALB, HIGH VALB       ; 5 bishop
        DB 88h, PSTH, LOW VALR, HIGH VALR       ; 6 rook
        DB 00h, KPSTH, LOW VALQ, HIGH VALQ      ; 7 queen
        ENDIF
        IF FTP
        IF !N48
; FTP: the end-game set's index, as the 6510's PSTIX2: the pages of PST2 and KPST's upper half (tools/
; pstgen.py repacks it: king end game at 80h + sq, queen end game at 88h + sq), the values VALxE (the pawn's
; VALP shared); the king 0 (EVAL adds its end-game table)
        ALIGN 32
PSTIX2: DB 0, 0, 0, 0                           ; -
        DB 00h, PST2H, LOW VALP, HIGH VALP      ; 1 pawn
        DB 08h, PST2H, LOW VALNE, HIGH VALNE    ; 2 knight
        DB 80h, KPSTH, 0, 0                     ; 3 king (EVAL adds it; with FKEV the value pages hold it)
        DB 0, 0, 0, 0                           ; -
        DB 80h, PST2H, LOW VALBE, HIGH VALBE    ; 5 bishop
        DB 88h, PST2H, LOW VALRE, HIGH VALRE    ; 6 rook
        DB 88h, KPSTH, LOW VALQE, HIGH VALQE    ; 7 queen
        ENDIF
; PHWT: the phase weight by type (N, B 1, R 2, Q 4; pawn, king 0), the 6510's PHW; VTINIT copies it to PHW
PHWT:   DB 0, 0, 1, 0, 0, 1, 2, 4
        ENDIF
        IF FCOLD
;------------------------------------------------------------------------------
; COLDCP - copy the cold code (cold.asm) to COLDRT, 4C00h
;
;   The four chunks travel in the upper halves of ZB2's pages 7, 9-11, which
;   are zeros in the program file and become Zobrist key bytes when ZINIT
;   runs; INIT1 copies them end to end before it jumps to ZINIT.
;   Clobbers: A, BC, DE, HL, flags.
;------------------------------------------------------------------------------
        IF !N48Z
COLDCP: ld      de,COLDRT
        ld      hl,COLDPG
.c:     ld      a,(hl)
        or      a
        ret     z
        inc     hl
        push    hl
        ld      h,a
        IF N48
        ld      l,0                     ; (HL = the chunk: A x 80h, half pages)
        srl     h
        rr      l
        set     7,h
        ELSE
        ld      l,80h
        ENDIF
        ld      bc,128
        ldir
        pop     hl
        jr      .c
        IF N48
COLDPG: DB      (HIGH N48B - 80h) * 2 + 7, (HIGH N48B - 80h) * 2 + 9, (HIGH N48B - 80h) * 2 + 10, (HIGH N48B - 80h) * 2 + 11, 0
        ELSE
COLDPG: DB      ZB2H + 7, ZB2H + 9, ZB2H + 10, ZB2H + 11, 0     ; (cold.asm's chunk pages, in chunk order)
        ENDIF
        ENDIF
        ENDIF

        IF FPPK
; PPCP: ppk.asm's chunks, the lower halves of ZB2's pages 1, 2 (and 3) in the file, end to end to PKRT.
; Clobbers A, BC, DE, HL.
PPCP:   ld      hl,ZB2 + 100h
        ld      de,PKRT
        ld      bc,128
        ldir
        ld      hl,ZB2 + 200h
        ld      c,128
        ldir
        IF PEND & 2
        ld      hl,ZB2 + 300h           ; chunk 2: 96 bytes
        ld      c,96
        ldir
        ENDIF
        ret
        ENDIF
        I1END 6
