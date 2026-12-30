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
; CalcSim Chess Poly-88 added the board array, castling rights, the e.p. square and
; the half-move clock; this file keeps that block byte for byte (PLIST ..
; SCORE, 38 bytes) and its routine names, so one harness drives the 8080
; engine, the 6510 engine and this one by symbol.
;
; Why value pages. CalcSim Chess Poly-88 looks up material and piece-square bonus
; through a table index per move. Here VTINIT folds both into one 16-bit value
; per (piece code, square), black's negated, so MAKE adds the arriving and
; subtracts the leaving value with no colour test and no multiplication: two
; loads with H = VTH + code and L = square. The change was made on the first
; day (10 Dec 2026), in the first Z80 core, which searched the 8080's trees
; exactly at 15,127 T-states per node (the 8080: 14,495 states per node).
;==============================================================================

;------------------------------------------------------------------------------
; INITT - make the engine ready for a new position
;
; The tables that depend only on the build (the line directions DIRT, the
; value tables VT and VT2, the LMR table, the castling masks CRM, CHKQ's attack
; table ATK and the Zobrist keys in ZB2) are built once per load by INIT1.
; Since 2026.2 INIT1's code lives in the upper halves of
; ZB2's piece pages, which ZINIT fills with key bytes as its very last act: the
; code that builds the tables is overwritten by the tables. I1DONE, a byte
; that is 0 in the program file, makes every later INITT skip it. Every call:
; an empty transposition table, the history cleared, the undo pointer reset.
;
;   In:       TTOFF (the table is cleared only when the engine owns page 2).
;   Out:      the tables ready; UNDOP = UNDO.
;   Clobbers: AF, BC, DE, HL, AF'.
;   Cycles:   the first call about 2.7 million T-states (45 frames at 60 Hz),
;             most of it ZINIT drawing the 4,352 key bytes in the 6510's
;             order and VTINIT; later calls only clear the table and history.
;------------------------------------------------------------------------------
        FINIBEG 2
        RUNONCE ENGINE
INITT:
        IF FTT2                         ; INIT1 lies in the pages of the second table: it runs before they are cleared
        ld      a,(I1DONE)
        or      a
        call    z,INIT1
        ENDIF
        IF FTT
        ld      a,(TTOFF)               ; FTT: an empty table (not without one:
        or      a                       ; page 2 is then the program's)
        call    z,TTCLR
        ENDIF
        IF !FTT2
        ld      a,(I1DONE)
        or      a
        call    z,INIT1                 ; the build-time tables, once per load
        ENDIF
        IF FHIST
        call    HCLR                    ; FHIST: after CRM's page fill (rows share its page)
        ld      hl,(HISTP0 << 8) + 08h  ; HCUR: code 1's row (HCT's entry for no code)
        ld      (HCUR),hl
        ENDIF
        ld      hl,UNDO0
        ld      (UNDOP),hl
        ret
I1DONE: DB      0                       ; 1 after INIT1 (0 in the file)
        FINIEND 2
        RUNSEND 0B780h

        IF FHIST
;------------------------------------------------------------------------------
; HCLR / HHALF - clear (INITT) or halve (THINK) the history counters
;
; The rows sit in the pages HISTP0 and HISTP1 whole and in the upper halves of
; HISTP2 and HISTP3 (vars.asm). Bytes that belong to no row are 0 and stay 0,
; so the sweep needs no row map. Halving at every THINK ages the counters, as
; CalcSim Chess C64 does: old cut-offs fade over a few moves.
;
;   In:       nothing.  Out: the rows cleared or halved.
;   Clobbers: F, DE, HL.
;   Cycles:   HHALF 35 T a byte on the MSX's Z80 (M1 waits included), about
;             27,000 T for the 768 bytes, once per THINK.
;------------------------------------------------------------------------------
HCLR:   ld      de,HCLR1
        jr      HSWEEP
; HHALF: halve every history counter (once per THINK, see above).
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
        JRF      nz,HHALF1
        ret
        ENDIF

;------------------------------------------------------------------------------
; NEWPOS: the start position. NEWGM: a new game from the position on the board.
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
; NEWGM: the game record starts at the current position: the score from scratch
; (CALCSC), no plies, the take-back list empty, the position kept for take-back
; (SNAPSV) and its key recorded (KEYREC).
NEWGM:  call    CALCSC
        ld      hl,0
        ld      (NPLY),hl
        ld      hl,UNDO0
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
        JRF      nz,.cb
        ld      hl,PLIST
        ld      b,32
.cp:    ld      (hl),0CCh
        inc     hl
        djnz    .cp
        ld      a,0CCh
        ld      (EPSQ),a
        IF FNGC
        call    HCLR                    ; nothing of the last game: its history alone changed 26 moves of 200 (BC, DE too are clobbered here)
        call    TTCLR
        xor     a
        ld      (TTGEN),a
        ENDIF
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
CALCSC:
        IF !FNET
        ld      hl,0
        ld      (SCORE),hl
        ENDIF
        IF FPP
        ld      a,l
        IF FPST
        ld      (PPLV),a                ; (FPST) the path's stack of kept terms: its first level, stale
        ld      hl,PPS
        ld      (PPSP),hl
        ld      (hl),a
        ld      hl,0
        ELSE
        ld      (PPOK),a                ; FPP: a position from outside: no kept term
        ENDIF
        ENDIF
        IF FPBB
        ld      (PBON),a                ; (FPBB) and no placement kept (PBSET builds it at THINK)
        ENDIF
        IF FTP && !FNET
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
        IF FNUM
        ld      l,EPCNL                 ; code 0's place counts all men
        inc     (hl)
        ENDIF
        and     0Fh                     ; A = the piece, L = its square again (VTGET sets H)
        ld      l,e
        ENDIF
        IF FTP && !FNET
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
        IF !FNET
        call    SCADDV
        ENDIF
.cs2:   inc     c
        ld      a,c
        cp      32
        jr      nz,.cs1
        IF FTP
        call    PHSUM                   ; FTP: the phase from the fresh counts (MAKE/UNMAKE keep it)
        ENDIF
        IF FPPL
        ld      de,PWSL                 ; (FPPL) the slots holding a pawn now, 0-terminated, for PPEV
        ld      c,1
.cp1:   ld      h,PLISTH
        ld      l,c
        ld      l,(hl)                  ; its square (0CCh: BRD's off-board 80h)
        ld      h,BRDH
        ld      a,(hl)
        and     7
        dec     a
        jr      nz,.cp2
        ld      a,c
        ld      (de),a
        inc     e
.cp2:   inc     c
        bit     5,c
        jr      z,.cp1
        xor     a
        ld      (de),a
        ENDIF
        jp      ZFULL                   ; the key from scratch

        IF FTP
; PHSUM (FTP) - PHASE = N + B + 2 R + 4 Q of both sides from the counts EPCN,
; uncapped, as CalcSim Chess C64's PHSUM (EVAL caps it at 24). Clobbers AF, B, HL.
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
        IF !FNOD || MACH != 2           ; (nobody calls it with a network: left out on the 128K alone, from FNOD on; the 48K's file holds it)
        IF !FNUM                        ; (the 48K's build has no caller)
VTGET:  add     a,VTH
        ld      h,a
        ld      e,(hl)
        set     3,l
        ld      d,(hl)
        ret
        ENDIF
        ENDIF
        IF !FNET
; SCADDV: SCORE += VT[piece A][square L] (see VTGET above).
SCADDV: call    VTGET
        ld      hl,(SCORE)
        add     hl,de
        ld      (SCORE),hl
        ret
        ENDIF
        IF !FGAP && !FNET               ; (nothing calls it)
SCSUBV: call    VTGET
        ld      hl,(SCORE)
        or      a
        sbc     hl,de
        ld      (SCORE),hl
        ret
        ENDIF

;------------------------------------------------------------------------------
; SNAPSV / SNAPLD - keep or restore the game's start position (board page,
; slot page, position block). ENG_TAKEBACK restores the start and replays the
; record, which is simpler and safer than keeping undo records for a whole game.
; Clobbers F, BC, DE, HL. About 12,700 T each (LDIR, 23 T a byte with the M1
; waits, 550 bytes).
;------------------------------------------------------------------------------
        IF N48Z
; (N48Z) SNAP is one page: the board, and the slots in its right halves.
SNAPSV: ld      hl,BRD
        ld      de,SNAP
        call    HALVES
        ld      hl,SLT
        ld      de,SNAP + 8
        call    HALVES
        ld      hl,PLIST
        ld      de,SNAPP
        ld      bc,POSLEN
        ldir
        ret
SNAPLD: ld      hl,SNAP
        ld      de,BRD
        call    HALVES
        ld      hl,SNAP + 8
        ld      de,SLT
        call    HALVES
        ld      hl,SNAPP
        ld      de,PLIST
        ld      bc,POSLEN
        ldir
        ret
; HALVES: eight bytes of every sixteen from HL on to DE on, a page's sixteen rows
HALVES: ld      a,16
.row:   ld      bc,8
        ldir
        ld      c,8
        add     hl,bc
        ex      de,hl
        add     hl,bc
        ex      de,hl
        dec     a
        jr      nz,.row
        ret
        ELSE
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
; SNAPLD: the position SNAPSV kept, back: the board, the slot page and the other
; position cells.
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
        ENDIF

;------------------------------------------------------------------------------
; KEYREC: ZGK[NPLY] = ZK, the game's key of the position at ply NPLY (read by
; REPS in the search and by ENG_STATE's threefold test). Since 2026.2 the
; 16-bit POSKEY of CalcSim Chess Poly-88 and its record GKEYS are gone; their only
; reader, ENG_STATE, tells positions apart by these keys now.
;------------------------------------------------------------------------------
KEYREC: ld      hl,(NPLY)               ; B2: ZK into ZGK (4 planes of 512)
        IF FRING
        add     hl,hl
        ld      h,ZGK >> 8
        ld      de,(ZK)
        ld      (hl),e
        inc     l
        ld      (hl),d
        dec     l
        inc     h
        ld      de,(ZK+2)
        ld      (hl),e
        inc     l
        ld      (hl),d
        ret
        ELSE
        IF FUST
        add     hl,hl                   ; (FUST: 4 bytes a position)
        add     hl,hl
        ld      bc,ZGK
        add     hl,bc
        ex      de,hl
        ld      hl,ZK
        ld      bc,4
        ldir
        ret
        ELSE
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
        ENDIF
        ENDIF

;------------------------------------------------------------------------------
; FENCMD - set up a position from a FEN string [1]
;
; INBUF holds "F <fen>", CR-terminated (ENG_SETFEN puts it there). The slots
; are filled as CalcSim Chess Poly-88 fills them: kings 0 and 16, the other pieces in
; board order (a8 .. h1) from 1 and 17. With FHM the half-move clock is read
; (as CalcSim Chess C64 does in its FHM builds), otherwise it is 0; the move number is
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
        IF FTUN
        jr      H0072
        ELSE
        jp      H0072
        ENDIF
.badp:  pop     hl
.bad:   call    NEWPOS
        IF FTUN
        jr      H012C
        ELSE
        jp      H012C
        ENDIF

; the set-up's two exits. The names are CalcSim Chess Poly-88's command-loop addresses; the harness stops on them.
H0072:  or      a                       ; (ENG_SETFEN: NC accepted)
        ret
H012C:  scf                             ; (CY refused)
        ret

; FENPC: letter A -> piece code B, Z if it is one. (the letters as a table searched by CPIR; clobbers
; C, E, HL, as FENCMD allows: it keeps HL on the stack across the call.)
FENPC:  ld      e,0                     ; E = the colour
        cp      'a'
        jr      c,.fp1
        sub     20h
        ld      e,8
.fp1:   ld      hl,FPTAB
        ld      bc,7
        cpir
        ret     nz                      ; not a piece letter
        ld      a,7                     ; the type: 7 - C (P 1 .. Q 7)
        sub     c
        or      e
        ld      b,a
        cp      a                       ; Z
        ret
FPTAB:  DB      "PNK", 0, "BRQ"          ; (0 never occurs in INBUF: ENG_SETFEN copies up to the 00h)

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
