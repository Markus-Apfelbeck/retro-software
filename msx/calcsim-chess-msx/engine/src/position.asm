;==============================================================================
; position.asm - the position: set-up, value tables, keys for the game, FEN
;
; Purpose. Everything that builds or rebuilds a position from nothing: the
; start position, a position from a FEN string, the score and keys computed
; from scratch, the snapshot of the game's start, and the constant tables
; that ENG_INIT computes once (line directions, value pages, attack vectors,
; castling masks, history rows).
;
; Lineage. The position block is MicroChess's: a list of 32 piece slots
; (slot 0 the white king, 16 the black king) with the board as a second view.
; CHESS8080-2026 added the board array, castling rights, the e.p. square and
; the half-move clock; this file keeps that block byte for byte (PLIST ..
; SCORE, 38 bytes) and its routine names, so one harness drives the 8080
; engine, the 6510 engine and this one by symbol.
;
; Why value pages. CHESS8080-2026 looks up material and piece-square bonus
; through a table index per move. Here VTINIT folds both into one 16-bit value
; per (piece code, square), black's negated, so MAKE adds the arriving and
; subtracts the leaving value with no colour test and no multiplication: two
; loads with H = VTH + code and L = square. The change was made on the first
; day (10 Dec 2026), in the first Z80 core, which searched the 8080's trees
; exactly at 15,127 T-states per node (the 8080: 14,495 states per node).
;==============================================================================

;------------------------------------------------------------------------------
; INITT - the tables that depend on nothing but the program
;
; DIRT[a - b + 77h] = the step that leads from square b towards square a, for
; every a on a line (rank, file, diagonal) through b; 0 otherwise. Then the
; value pages, the LMR table, the castling-right masks, CHKQ's attack table,
; the Zobrist keys, the history rows and the undo pointer.
;
;   In:       TTOFF (the table is cleared only when the engine owns page 2).
;   Out:      DIRT, VT (and VT2), LMRT, CRM, ATK, the key pages, HIST; UNDOP.
;   Clobbers: AF, BC, DE, HL, AF'.
;   Cycles:   cold; on 11 Dec 2026 ENG_INIT took 2.74 million T-states
;             (45.9 frames at 60 Hz) besides the table clear, most of it
;             ZINIT drawing the 4,352 key bytes in the 6510's order.
;------------------------------------------------------------------------------
INITT:
        IF FTT
        ld      a,(TTOFF)               ; FTT: an empty table (not without one:
        or      a                       ; page 2 is then the program's)
        call    z,TTCLR
        ENDIF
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
        call    VTINIT
        IF FLMR
        call    LMRINI                  ; the LMR table at 7F00h
        ENDIF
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
.crx:   call    ATKINI
        call    ZINIT                   ; the key tables
        IF FHIST
        call    HCLR                    ; FHIST: after CRM's page fill (rows share its page)
        ld      hl,(HISTP0 << 8) + 08h  ; HCUR: code 1's row (HCT's entry for no code)
        ld      (HCUR),hl
        ENDIF
        ld      hl,UNDO
        ld      (UNDOP),hl
        ret

        IF FHIST
;------------------------------------------------------------------------------
; HCLR / HHALF - clear (INITT) or halve (THINK) the history counters
;
; The rows sit in the pages HISTP0 and HISTP1 whole and in the upper halves of
; HISTP2 and HISTP3 (vars.asm). Bytes that belong to no row are 0 and stay 0,
; so the sweep needs no row map. Halving at every THINK ages the counters, as
; CHESS64 does: old cut-offs fade over a few moves.
;
;   In:       nothing.  Out: the rows cleared or halved.
;   Clobbers: F, DE, HL.
;   Cycles:   HHALF 35 T a byte on the MSX's Z80 (M1 waits included), about
;             27,000 T for the 768 bytes, once per THINK.
;------------------------------------------------------------------------------
HCLR:   ld      de,HCLR1
        jr      HSWEEP
HHALF:  ld      de,HHALF1
HSWEEP: ld      hl,HISTP0 << 8
        call    .run
        ld      h,HISTP1
        call    .run
        ld      hl,(HISTP2 << 8) + 80h
        call    .run
        ld      hl,(HISTP3 << 8) + 80h
.run:   push    de
        ret                             ; (jp (de): to HCLR1 or HHALF1, which return to the caller)
HCLR1:  ld      (hl),0
        inc     l
        jr      nz,HCLR1
        ret
HHALF1: srl     (hl)
        inc     l
        jr      nz,HHALF1
        ret
        ENDIF

;------------------------------------------------------------------------------
; ATKINI - the attack-vector table for CHKQ and SEE
;
; ATK[d + 77h], for d = (square of a piece) - (square of a king), holds the
; bits of the piece codes that attack the king from there when the line
; between is empty: 01h white pawn, 02h knight, 04h king, 08h black pawn, 10h
; bishop, 20h rook, 40h queen. The bit of each code is at ATK[0F0h + code]
; (PBITS). One AND of the two bytes answers "can this piece attack that
; square at all?", which rules out most moves before any ray is walked; it is
; the 0x88 board's classic difference table [1]. Runs after DIRT exists.
;
;   In:       DIRT.  Out: the ATK page.
;   Clobbers: AF, BC, DE, HL.
;   Cycles:   cold (once per ENG_INIT).
;
; [1] Chess Programming Wiki, "0x88", section "Square Relations",
;     https://www.chessprogramming.org/0x88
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

;------------------------------------------------------------------------------
; VTINIT - the value pages
;
; Page VTH + code holds, for every square sq of piece code (1-15), the piece's
; material + piece-square value in white's view: the low byte at [sq], the
; high byte at [sq + 8] (the 0x88 right half). Black's values are negated, so
; MAKE adds and subtracts them without a colour test. Kings are 0: EVAL adds
; the king tables itself, because they change with the game phase. With FTP a
; second pass writes the end-game set (PSTIX2) into the lower halves of the
; pages VT2H + code (ZB2's; ZINIT, which runs after, writes only their upper
; halves), and PHW gets the phase weights.
;
;   In:       PSTIX (PSTIX2), the PST pages.  Out: VT, VT2, PHW.
;   Clobbers: AF, BC, DE, HL.
;   Cycles:   cold (once per ENG_INIT).
;------------------------------------------------------------------------------
VTINIT: ld      hl,VT
        ld      de,VT+1
        ld      bc,1000h-1
        ld      (hl),0
        ldir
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
; VTSET - one set: A = the pages' base, HL = its index (PSTIX layout). Every
; piece code 1-3, 5-7, 9-11, 13-15 (codes AND 3 = 0 have no piece: 0, 4, 8, 12,
; whose VT pages hold CRM, ATK and history rows), every square; kings get 0.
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

;------------------------------------------------------------------------------
; PSQV - material + piece-square value of one piece on one square
;
;   In:       A = piece code, B = square (0x88), VTPIX = the set's index.
;   Out:      DE = the value in the owner's view (kings 0).
;   Clobbers: AF, DE, HL.
;   Cycles:   cold (only VTSET calls it).
;------------------------------------------------------------------------------
PSQV:   ld      d,a
        and     7
        cp      3
        jr      z,.king
        add     a,a
        add     a,a
        ld      hl,(VTPIX)              ; PSTIX, or PSTIX2 for FTP's end-game set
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
.king:  ld      de,0
        ret

;------------------------------------------------------------------------------
; NEWPOS - the start position; NEWGM - a new game from the position on board
;
; NEWPOS places MicroChess's 16 white pieces from SETUP and mirrors each into
; slot + 16 for Black; NEWGM computes score and keys, empties the game record
; and the undo stack, and keeps the start in SNAP (for take-backs and for the
; opening book, which plays only from the standard start: BOOKOK).
;
;   In:       nothing (NEWGM: the board, slots and block as set up).
;   Out:      the position, SCORE, ZK, NPLY = 0, UNDOP, SNAP, GKEYS[0], ZGK[0].
;   Clobbers: AF, BC, DE, HL, BC', DE', HL'.
;   Cycles:   cold (once per game or set-up).
;------------------------------------------------------------------------------
NEWPOS: call    CLRPOS
        ld      de,SETUP
        ld      c,0                     ; C = slot
.np1:   ld      a,(de)
        ld      b,a                     ; B = piece
        inc     de
        ld      a,(de)
        inc     de
        push    de
        ld      e,a                     ; E = square
        call    PUTPC                   ; white piece in slot C
        ld      a,b
        or      8
        ld      b,a
        ld      a,e
        xor     70h
        ld      e,a
        ld      a,c
        add     a,16
        ld      c,a
        call    PUTPC                   ; black twin in slot C + 16
        ld      a,c
        sub     15
        ld      c,a
        pop     de
        cp      16
        jr      nz,.np1
        xor     a
        ld      (STM),a
        ld      (HMC),a
        ld      a,0Fh
        ld      (CASTL),a
        ld      a,1
        ld      (BOOKOK),a
NEWGM:  call    CALCSC
        ld      hl,0
        ld      (NPLY),hl
        ld      hl,UNDO
        ld      (UNDOP),hl
        call    SNAPSV
        jp      KEYREC

; PUTPC - piece B on square E as slot C (board, slot page, piece list). Keeps B, C, DE; clobbers F, HL.
PUTPC:  ld      h,BRDH
        ld      l,e
        ld      (hl),b
        inc     h                       ; SLTH
        ld      (hl),c
        ld      h,PLISTH
        ld      l,c
        ld      (hl),e
        ret

; CLRPOS - an empty board, all slots captured, no e.p. square. The board's
; off-board bytes (L AND 88h non-zero) get the sentinel 80h, so a ray step in
; GENC is add, load, test: own pieces and the edge both fail one compare
; (11 Dec 2026, part of the generator pass that took the Z80 from 12,451 to
; 10,363 T-states per node). Clobbers AF, B, HL.
CLRPOS: ld      hl,BRD
.cb:    ld      a,l
        and     88h
        jr      z,.cb1
        ld      a,80h
.cb1:   ld      (hl),a
        inc     l
        jr      nz,.cb
        ld      hl,PLIST
        ld      b,32
.cp:    ld      (hl),0CCh
        inc     hl
        djnz    .cp
        ld      a,0CCh
        ld      (EPSQ),a
        ret

;------------------------------------------------------------------------------
; CALCSC - score, counts, phase and key from scratch
;
; SCORE (material + piece-square, kings excluded, white's view); with FTP also
; SCORE2 (the end-game set) and PHASE; with FPC the piece counts EPCN; and the
; Zobrist key (ZFULL). MAKE and UNMAKE keep all of these incrementally; the
; harness compares them with CALCSC's after every move of random walks, the
; check that found two MAKE defects on 10 Dec 2026 (zobrist.asm).
;
;   In:       PLIST, BRD.  Out: SCORE, SCORE2, PHASE, EPCN, ZK; PPOK = 0.
;   Clobbers: AF, BC, DE, HL, BC', DE', HL'.
;   Cycles:   cold (set-up, take-back).
;------------------------------------------------------------------------------
CALCSC: ld      hl,0
        ld      (SCORE),hl
        IF FPP
        ld      a,l
        ld      (PPOK),a                ; FPP: a position from outside: no kept term
        ENDIF
        IF FTP
        ld      (SCORE2),hl             ; FTP: the end-game score from 0 too
        ENDIF
        IF FPC
        ld      hl,EPCN                 ; FPC: the counts start at 0
        ld      b,16
.cs0:   ld      (hl),0
        inc     l
        djnz    .cs0
        ENDIF
        ld      c,0
.cs1:   ld      h,PLISTH
        ld      l,c
        ld      a,(hl)
        cp      0CCh
        jr      z,.cs2
        ld      l,a                     ; L = square
        ld      h,BRDH
        ld      a,(hl)                  ; A = piece
        IF FPC
        ld      e,l                     ; FPC: count the piece (E is free: SCADDV sets DE)
        or      EPCNL
        ld      l,a
        ld      h,EPCNH
        inc     (hl)
        and     0Fh                     ; A = the piece, L = its square again (VTGET sets H)
        ld      l,e
        ENDIF
        IF FTP
        push    hl                      ; FTP: SCORE2 += VT2[piece][square]
        push    af
        add     a,VT2H
        ld      h,a
        ld      e,(hl)
        set     3,l
        ld      d,(hl)
        ld      hl,(SCORE2)
        add     hl,de
        ld      (SCORE2),hl
        pop     af
        pop     hl
        ENDIF
        call    SCADDV
.cs2:   inc     c
        ld      a,c
        cp      32
        jr      nz,.cs1
        IF FTP
        call    PHSUM                   ; FTP: the phase from the fresh counts (MAKE/UNMAKE keep it)
        ENDIF
        jp      ZFULL                   ; the key from scratch

        IF FTP
; PHSUM (FTP) - PHASE = N + B + 2 R + 4 Q of both sides from the counts EPCN,
; uncapped, as CHESS64's PHSUM (EVAL caps it at 24). Clobbers AF, B, HL.
PHSUM:  ld      h,EPCNH
        ld      l,EPCNL+6
        ld      a,(hl)                  ; 2 x (the rooks)
        ld      l,EPCNL+14
        add     a,(hl)
        add     a,a
        ld      b,a
        ld      l,EPCNL+7               ; + 4 x (the queens)
        ld      a,(hl)
        ld      l,EPCNL+15
        add     a,(hl)
        add     a,a
        add     a,a
        add     a,b
        ld      l,EPCNL+2               ; + the knights and bishops
        add     a,(hl)
        ld      l,EPCNL+10
        add     a,(hl)
        ld      l,EPCNL+5
        add     a,(hl)
        ld      l,EPCNL+13
        add     a,(hl)
        ld      (PHASE),a
        ret
        ENDIF

; VTGET - DE = VT[piece A][square L]. SCADDV / SCSUBV: SCORE +/-= that value.
; B and C are kept; AF, DE, HL change. VTGET costs 50 T on the MSX's Z80 with
; its RET; MAKE does not call it, it inlines the same loads.
VTGET:  add     a,VTH
        ld      h,a
        ld      e,(hl)
        set     3,l
        ld      d,(hl)
        ret
SCADDV: call    VTGET
        ld      hl,(SCORE)
        add     hl,de
        ld      (SCORE),hl
        ret
SCSUBV: call    VTGET
        ld      hl,(SCORE)
        or      a
        sbc     hl,de
        ld      (SCORE),hl
        ret

;------------------------------------------------------------------------------
; SNAPSV / SNAPLD - keep or restore the game's start position (board page,
; slot page, position block). ENG_TAKEBACK restores the start and replays the
; record, which is simpler and safer than keeping undo records for a whole game.
; Clobbers F, BC, DE, HL. About 12,700 T each (LDIR, 23 T a byte with the M1
; waits, 550 bytes).
;------------------------------------------------------------------------------
SNAPSV: ld      hl,BRD
        ld      de,SNAP
        ld      bc,256
        ldir
        ld      hl,SLT
        ld      de,SNAP+100h
        ld      bc,256
        ldir
        ld      hl,PLIST
        ld      de,SNAPP
        ld      bc,POSLEN
        ldir
        ret
SNAPLD: ld      hl,SNAP
        ld      de,BRD
        ld      bc,256
        ldir
        ld      hl,SNAP+100h
        ld      de,SLT
        ld      bc,256
        ldir
        ld      hl,SNAPP
        ld      de,PLIST
        ld      bc,POSLEN
        ldir
        ret

;------------------------------------------------------------------------------
; POSKEY - CHESS8080-2026's 16-bit position key; KEYREC - record the keys
;
; POSKEY: DE = rotl16(key) XOR piece over the board, then the square into the
; high byte, then the side, castling and e.p. KEYREC stores it for ply NPLY in
; GKEYS (the game's threefold-repetition claims, ENG_STATE) and the 32-bit ZK
; into ZGK (the search's repetition test, REPS), four planes of 512 bytes as
; CHESS64 keeps them.
;
;   In:       the position, NPLY, ZK.  Out: GKEYS[NPLY], ZGK[NPLY].
;   Clobbers: POSKEY AF, DE, HL; KEYREC AF, BC, DE, HL.
;   Cycles:   cold (once per game move).
;------------------------------------------------------------------------------
POSKEY: ld      de,0
        ld      hl,BRD
.py1:   ld      a,l
        and     88h
        jr      nz,.py3
        ld      a,(hl)
        or      a
        jr      z,.py3
        ex      de,hl
        add     hl,hl                   ; key = rotl16(key) XOR piece
        jr      nc,.py2
        inc     hl
.py2:   xor     l
        ld      l,a
        ld      a,e                     ; ... XOR square into the high byte
        xor     h
        ld      h,a
        ex      de,hl
.py3:   inc     l
        ld      a,l
        cp      78h
        jr      nz,.py1
        ld      a,(STM)
        xor     e
        ld      e,a
        ld      a,(CASTL)
        xor     d
        ld      d,a
        ld      a,(EPSQ)
        add     a,e
        ld      e,a
        ret
KEYREC: call    POSKEY
        ld      hl,(NPLY)
        push    hl
        add     hl,hl
        ld      bc,GKEYS
        add     hl,bc
        ld      (hl),e
        inc     hl
        ld      (hl),d
        pop     hl                      ; ZK into ZGK (4 planes of 512)
        ld      bc,ZGK
        add     hl,bc
        ld      de,ZK
        ld      b,4
.kr1:   ld      a,(de)
        ld      (hl),a
        inc     h
        inc     h
        inc     e
        djnz    .kr1
        ret

;------------------------------------------------------------------------------
; FENCMD - set up a position from a FEN string [1]
;
; INBUF holds "F <fen>", CR-terminated (ENG_SETFEN puts it there). The slots
; are filled as CHESS8080-2026 fills them: kings 0 and 16, the other pieces in
; board order (a8 .. h1) from 1 and 17. With FHM the half-move clock is read
; (as CHESS64 does in its FHM builds), otherwise it is 0; the move number is
; ignored. Castling rights without their king and rook at home are dropped.
;
;   In:       INBUF.
;   Out:      ends at H0072 (accepted, NC) or H012C (refused, CY; the start
;             position is set instead).
;   Clobbers: AF, BC, DE, HL, BC', DE', HL'.
;   Cycles:   cold.
;
; [1] S. J. Edwards, "Portable Game Notation Specification and Implementation
;     Guide", 1994, section 16.1 (FEN).
;------------------------------------------------------------------------------
FENCMD: ld      hl,INBUF+1
        call    SKIPSP
        push    hl
        call    CLRPOS
        ld      a,1
        ld      (MTMP),a                ; next white slot
        ld      a,17
        ld      (MTMP+1),a              ; next black slot
        ld      d,70h                   ; D = square (a8)
        pop     hl
.fn1:   ld      a,(hl)
        inc     hl
        cp      ' '
        jr      z,.fn5
        cp      0Dh
        jp      z,.bad
        cp      '/'
        jr      nz,.fn2
        ld      a,d                     ; next rank down
        and     0F0h
        sub     10h
        ld      d,a
        jr      .fn1
.fn2:   cp      '1'
        jp      c,.bad
        cp      '9'
        jr      nc,.fn3
        sub     '0'                     ; empty squares
        add     a,d
        ld      d,a
        jr      .fn1
.fn3:   push    hl
        call    FENPC                   ; B = piece code
        jp      nz,.badp
        ld      a,d
        and     88h
        jp      nz,.badp
        ld      a,b
        and     7
        cp      3
        jr      nz,.fn4
        ld      a,b                     ; king: slot 0 or 16
        and     8
        add     a,a
        ld      c,a
        jr      .fn4b
.fn4:   ld      a,b
        and     8
        ld      hl,MTMP
        jr      z,.fn4a
        inc     hl
.fn4a:  ld      c,(hl)
        inc     (hl)
        ld      a,c
        and     0Fh
        jp      z,.badp                 ; more than 15 pieces besides the king
.fn4b:  ld      e,d
        call    PUTPC
        inc     d
        pop     hl
        jr      .fn1
.fn5:   call    SKIPSP
        ld      a,(hl)
        or      20h
        ld      b,0
        cp      'w'
        jr      z,.fn6
        ld      b,8
        cp      'b'
        jp      nz,.bad
.fn6:   ld      a,b
        ld      (STM),a
        inc     hl
        call    SKIPSP
        ld      c,0
.fn7:   ld      a,(hl)
        inc     hl
        ld      b,1
        cp      'K'
        jr      z,.fn8
        ld      b,2
        cp      'Q'
        jr      z,.fn8
        ld      b,4
        cp      'k'
        jr      z,.fn8
        ld      b,8
        cp      'q'
        jr      z,.fn8
        cp      '-'
        jr      z,.fn7
        dec     hl
        jr      .fn9
.fn8:   ld      a,c
        or      b
        ld      c,a
        jr      .fn7
.fn9:   ld      a,c
        ld      (CASTL),a
        call    SKIPSP
        ld      a,(hl)
        cp      'a'
        jr      c,.fn10
        cp      'i'
        jr      nc,.fn10
        sub     'a'                     ; en passant square
        ld      c,a
        inc     hl
        ld      a,(hl)
        sub     '1'
        add     a,a
        add     a,a
        add     a,a
        add     a,a
        or      c
        ld      (EPSQ),a
.fn10:
        IF FHM
        ld      c,0                     ; FHM: the halfmove clock, when given, as the 6510 with
.fh1:   ld      a,(hl)                  ; FHM: skip the e.p. field, the spaces, then C = 10 C + digit
        cp      ' '                     ; while digits follow (8 bits)
        jr      z,.fh2
        cp      13
        jr      z,.fh4
        inc     hl
        jr      .fh1
.fh2:   call    SKIPSP
.fh3:   ld      a,(hl)
        sub     '0'
        cp      10
        jr      nc,.fh4
        ld      b,a
        ld      a,c
        add     a,a
        add     a,a
        add     a,c
        add     a,a
        add     a,b
        ld      c,a
        inc     hl
        jr      .fh3
.fh4:   push    bc
        ENDIF
        ld      a,(PLIST)
        cp      0CCh
        IF FHM
        jr      z,.badp                 ; no white king (.badp drops the clock)
        ELSE
        jr      z,.bad                  ; no white king
        ENDIF
        ld      a,(PLIST+16)
        cp      0CCh
        IF FHM
        jr      z,.badp
        ELSE
        jr      z,.bad                  ; no black king
        ENDIF
        call    FIXCR
        xor     a
        ld      (BOOKOK),a
        IF FHM
        pop     bc
        ld      a,c
        ENDIF
        ld      (HMC),a
        call    NEWGM
        jp      H0072
.badp:  pop     hl
.bad:   call    NEWPOS
        jp      H012C

; the set-up's two exits. The names are CHESS8080-2026's command-loop addresses; the harness stops on them.
H0072:  or      a                       ; (ENG_SETFEN: NC accepted)
        ret
H012C:  scf                             ; (CY refused)
        ret

; FENPC - letter A -> piece code B, Z if it is one (C, B change).
FENPC:  ld      c,0
        cp      'a'
        jr      c,.fp1
        sub     20h
        ld      c,8
.fp1:   ld      b,1
        cp      'P'
        jr      z,.fp2
        ld      b,2
        cp      'N'
        jr      z,.fp2
        ld      b,3
        cp      'K'
        jr      z,.fp2
        ld      b,5
        cp      'B'
        jr      z,.fp2
        ld      b,6
        cp      'R'
        jr      z,.fp2
        ld      b,7
        cp      'Q'
        ret     nz
.fp2:   ld      a,b
        or      c
        ld      b,a
        xor     a
        ret

; FIXCR - no castling right without its king and rook at home (CRCHK).
FIXCR:  ld      de,CRCHK
.fx1:   ld      a,(de)
        or      a
        ret     z
        ld      c,a                     ; C = the right
        inc     de
        ld      a,(de)
        ld      l,a
        ld      h,BRDH
        inc     de
        ld      a,(de)                  ; the piece that must stand there
        inc     de
        cp      (hl)
        jr      z,.fx1
        ld      a,c
        cpl
        ld      hl,CASTL
        and     (hl)
        ld      (hl),a
        jr      .fx1

; SKIPSP - HL past spaces.
SKIPSP: ld      a,(hl)
        cp      ' '
        ret     nz
        inc     hl
        jr      SKIPSP
