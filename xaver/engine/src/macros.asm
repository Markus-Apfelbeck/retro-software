;==============================================================================
; macros.asm - the engine's inline building blocks, shared by several files
;
; Each macro is code that runs on every node or nearly so (the key update in
; MAKE and UNMAKE, the score negation in the search, the history row in the
; generator), where a CALL and RET (18 + 11 T on the MSX's Z80, M1 waits
; included) would cost a fifth to a third of the work itself. They are
; included before the code (core.asm) and expand where they are used.
;==============================================================================

;------------------------------------------------------------------------------
; ZT - toggle one piece on one square in the 32-bit position key (Zobrist)
;
; The position key is the XOR of a random 32-bit number per (piece code,
; square), as in Zobrist's hashing [1]; making or unmaking a move toggles the
; pieces that moved. The four key bytes are kept in the alternate register set
; (C byte 0, B byte 1, E byte 2, D byte 3), so MAKE toggles them with EXX and
; no memory traffic. The random numbers sit in the free halves of pages the
; engine already has: the value page of each piece code (VTH + code) keeps its
; piece-square values in the low half, key byte 0 at L | 80h and key byte 1 at
; L | 88h, the 0x88 board's off-board columns, which hold nothing else; the
; code's page in the ZB2 block (ZB2H - VTH pages higher) holds bytes 2 and 3 the
; same way. One square index L therefore reaches all four bytes by setting and
; clearing two bits.
;
;   In:       A = piece code, L = square (0x88), the alternate set active.
;   Out:      C, B, E, D (alternate) = the key with that piece toggled.
;   Clobbers: AF, H, L (bits 7 and 3 of L changed).
;   Cycles:   133 T on the MSX's Z80, M1 waits included.
;
; [1] Albert L. Zobrist, "A New Hashing Method with Application for Game
;     Playing", Technical Report 88, University of Wisconsin, 1970.
        MACRO   ZT
        add     a,VTH
        ld      h,a
        set     7,l
        ld      a,(hl)
        xor     c
        ld      c,a
        set     3,l
        ld      a,(hl)
        xor     b
        ld      b,a
        ld      a,h
        add     a,ZB2H - VTH
        ld      h,a
        ld      a,(hl)
        xor     d
        ld      d,a
        res     3,l
        ld      a,(hl)
        xor     e
        ld      e,a
        ENDM


;------------------------------------------------------------------------------
; NEGM - negate a 16-bit score in HL (negamax's sign flip between plies)
;
; Two's-complement negation, the inline form of NEGHL: 0 - L, then 0 - H with
; the borrow (SBC A,A turns the borrow into 00h or FFh). The Z80 has NEG only
; for A, so a 16-bit negate is six instructions.
;
;   In:       HL = score.   Out: HL = -score.   Clobbers: AF.
;   Cycles:   30 T on the MSX's Z80, M1 waits included.
        MACRO   NEGM
        xor     a
        sub     l
        ld      l,a
        sbc     a,a
        sub     h
        ld      h,a
        ENDM


;------------------------------------------------------------------------------
; HROW - select the history-heuristic row of a piece before its moves are
; generated
;
; The history heuristic [2] counts how often a quiet move (piece, target) caused
; a cut-off and orders quiet moves by that count. Its table has a row per piece
; code; HCT gives each row's address. The move generator calls HROW once per
; piece and then reads HCUR for every target square. The 6510 edition patches
; the row's address into its own instructions instead (self-modifying code);
; the Z80 keeps it in HCUR, one memory word, which GEN reads per move. Added
; with CalcSim Chess C64's LEO III history heuristic on 11 Dec 2026 (search trees equal
; to the 6510's).
;
;   In:       A = piece code.   Out: HCUR = the row's address.
;   Keeps:    A, BC.   Clobbers: E, HL, flags.
;   Cycles:   79 T on the MSX's Z80, M1 waits included.
;
; [2] Jonathan Schaeffer, "The History Heuristic and Alpha-Beta Search
;     Enhancements in Practice", IEEE Transactions on Pattern Analysis and
;     Machine Intelligence 11, no. 11 (1989): 1203-1212.
        MACRO   HROW
        ld      e,a
        add     a,a
        add     a,LOW HCT
        ld      l,a
        ld      h,HIGH HCT
        ld      a,(hl)
        inc     l
        ld      h,(hl)
        ld      l,a
        ld      (HCUR),hl
        ld      a,e
        ENDM

; NOCROSS skip, n (Xaver; together with UNMAKE's copy in the alternate set, MAKEQ and ILLEG
; from IX: 15,697 -> 15,175 Z80 T a node, 5,599 -> 5,365 R800 cycles; adopted): pad with zeros so that the n bytes that start skip bytes from
; here lie in one 256-byte page. Put it where the pad is never executed (after a RET or JP). skip and n are
; numbers, not label differences (forward references in IF are unstable between passes); an ASSERT after the
; loop names the window by its labels and fails the build if an edit changes its size or place.
; Why: the turbo R's DRAM runs in page mode with 256-byte rows; an instruction fetch from another row than
; the last access costs the R800 a wait (chip-r800 DramWaits; MSX turbo R Technical Handbook 1.2.5). A loop
; whose body crosses a row pays it on every pass. The Z80 has no such cost: the pad only shifts the code.
        MACRO   NOCROSS skip, n
        IF      ((($ + skip) & 0FFh) + n) > 100h
        DS      100h - (($ + skip) & 0FFh), 0
        ENDIF
        ENDM

; ADDSXM / SUBSXM (Xaver): DE += A or DE -= A, A a signed byte; clobbers A, B, C and the
; flags, keeps H and L. EVAL's four king terms used CALL ADDSX/SUBSX; inline, the sign is formed first (RLA,
; SBC A,A) so that the add and its carry need no branch: 10 one-byte register instructions, 50 Z80 T (the call
; with its RET 70-80 T) and about 10 R800 cycles with no stack access (the call: two stack writes, two reads).
        MACRO   ADDSXM
        ld      c,a
        rla
        sbc     a,a                     ; A = the sign's byte: 00h or 0FFh
        ld      b,a
        ld      a,c
        add     a,e
        ld      e,a
        ld      a,b
        adc     a,d
        ld      d,a
        ENDM
        MACRO   SUBSXM
        ld      c,a
        rla
        sbc     a,a
        ld      b,a
        ld      a,e
        sub     c
        ld      e,a
        ld      a,d
        sbc     a,b
        ld      d,a
        ENDM

; SEGOUT: the mapper's page-2 register gets A (port FEh). On the ZX Spectrum the ULA owns port FEh (border, speaker,
; MIC) and there are no segments. The table-less ZX build (MACH 1, 2026.1) keeps the instruction, byte for byte its
; release, and never reaches it (TTOFF, keep page 2: gated); with ZXTT the table is on, the table's code runs, and
; the macro is empty. On the T100 (MACH 3) it is empty too: there are no segments.
        MACRO   SEGOUT
        IF MACH = 2
        ld      (BANKSH),a              ; the 128K: port 7FFDh (A15, A1 low) with A = 50h + bank (A14 high for the
        out     (0FDh),a                ; +2A/+3, ROM 1, the normal screen); the shadow first, for the interrupt
        ELSE
        IF !(MACH = 1 && ZXTT) && (MACH != 3)
        out     (0FEh),a
        ENDIF
        ENDIF
        ENDM

; RAMBACK (MACH 2): the engine's RAM bank (0) back at C000h; keeps every register and flag but A's value is kept too
        MACRO   RAMBACK
        IF MACH = 2
        push    af
        ld      a,ZXRAM
        SEGOUT
        pop     af
        ENDIF
        ENDM

; TSTKIN, TSTKOUT (FSTK): around a table bank at C000h, the small stack in bank 5 in and the engine's own back. No
; flag and no register changes. Nothing pushed before TSTKIN can be popped before TSTKOUT.
        MACRO   TSTKIN
        IF FSTK
        ld      (TSPS),sp
        ld      sp,TSTK
        ENDIF
        ENDM
        MACRO   TSTKOUT
        IF FSTK
        ld      sp,(TSPS)
        ENDIF
        ENDM

; UPUSH (FUST): the state before a move, CASTL .. PHASE, on the stack: six words, 162 T. UNMAKE pops them, after the
; victim's word (MCAP, MCSL), which the caller pushes when the move is made. Clobbers HL.
        MACRO   UPUSH
        ld      hl,(CASTL)              ; CASTL, EPSQ
        push    hl
        ld      hl,(HMC)                ; HMC, SCORE
        push    hl
        ld      hl,(SCORE+1)            ; SCORE, ZK
        push    hl
        ld      hl,(ZK+1)
        push    hl
        ld      hl,(ZK+3)               ; ZK, SCORE2
        push    hl
        ld      hl,(SCORE2+1)           ; SCORE2, PHASE
        push    hl
        ENDM

        IF FMVG
        MACRO   MVROOMB
;------------------------------------------------------------------------------
; MVROOM (FMVG) - does this node's move list still fit below MVLIM?
;
;   Until Xaver III.1 a node was searched whenever the stack's end lay below
;   MVLIM, whatever its own list needed: with four queens a side the list
;   passed MVLIM by 77 entries and ran over TTPLY and the API's cells
;   (calcsim #4521). Here the node's entries are bounded by the side's piece
;   counts: a piece's most pseudo-legal moves plus its captures once more
;   (DEFAPP copies a deferred capture): queen 27 + 8, rook 14 + 4, bishop
;   13 + 4, knight 8 + 8, pawn 12 (three moves, four promotions each), king
;   8 + 2 + 8, and one for the table's move. SEARCH asks only above MVSAFE, so
;   ordinary nodes never come here.
;   Out:      CY: the list could pass MVLIM.
;   Clobbers: AF, BC, DE, HL.
;------------------------------------------------------------------------------
        ld      a,(STM)
        or      EPCNL + 1
        ld      l,a
        ld      h,EPCNH
        ld      de,MVRW                 ; the weights by code, 1-7 (kings are counted or not: code 3 weighs 0)
        ld      c,19                    ; the king and the table's move
        ld      b,7
.r1:    ld      a,(hl)
        or      a
        jr      z,.r3
        push    bc
        ld      b,a
        ld      a,(de)
.r2:    ld      c,a                     ; (C = the weight, A' unused: the sum saturates below)
        ex      (sp),hl                 ; HL = BC saved: L = the sum
        add     a,l
        jr      nc,.r4
        ld      a,255
.r4:    ld      l,a
        ex      (sp),hl
        ld      a,c
        djnz    .r2
        pop     bc
.r3:    inc     l
        inc     de
        djnz    .r1
        ld      l,c                     ; MVPUT + 4 x the bound > MVLIM?
        ld      h,0
        add     hl,hl
        add     hl,hl
        ld      de,(MVPUT)
        add     hl,de
        ex      de,hl
        ld      hl,MVLIM
        or      a
        sbc     hl,de
        ret
MVRW:   DB      12, 16, 0, 0, 17, 18, 35
        ENDM
        ENDIF

; VDELTA (FVD8): DE = the change of a score when the piece of value page H goes from C to B, read off the low bytes
; alone (its material cancels, the rest is a signed byte). Clobbers A, L.
        MACRO   VDELTA
        ld      l,b
        ld      a,(hl)
        ld      l,c
        sub     (hl)
        ld      e,a
        add     a,a
        sbc     a,a
        ld      d,a
        ENDM

; PICKB gone (FPKX): PICK's selection, inline in the search's move loop and as a routine for the root's sort. The end is
; tested on one byte first, the zero-scored rest passes on INCHK's own sign, an improvement in the scan is out of line.
;   In:       HL = MVCUR.
;   Out:      to 'gone' if no move is left; else on, the best entry at MVCUR.
;   Clobbers: AF, BC, DE, HL.
PKSWL   DEFL    0
        MACRO   PICKB gone
        ld      a,(MVHI)
        cp      l
        jr      z,.end
.pk0:   ld      a,(INCHK)
        or      a
        jp      m,.in
        ld      a,(MVHI)                ; B = entries left = (MVHI - MVCUR) / 4
        sub     l                       ; (a node has fewer than 256)
        ld      b,a
        ld      a,(MVHI+1)
        sbc     a,h
        rra
        rr      b
        rra
        rr      b
        inc     l
        inc     l
        inc     l                       ; HL: the score byte of the first entry
        ld      (PKBEST),hl
        ld      a,(hl)
        inc     a
        ld      c,a                     ; C = best score so far + 1
        dec     b
        jr      z,.done
        ld      de,4
.scan:  add     hl,de
        ld      a,(hl)
        cp      c
        jr      nc,.more                ; strictly better (the first maximum wins)
        djnz    .scan
.done:  dec     c
        jr      nz,.swap
        ld      a,(INCHK)               ; only 0-scored moves left: stop scanning
        or      80h
        ld      (INCHK),a
        jr      .swap
.end:   ld      a,(MVHI+1)
        cp      h
        jr      nz,.pk0
        jp      gone
.more:  inc     a
        ld      c,a
        ld      (PKBEST),hl
        djnz    .scan
        jr      .done
.swap:  ld      de,(PKBEST)
        dec     e
        dec     e
        dec     e                       ; DE = the best entry
        ld      hl,(MVCUR)
        ld      a,l
        cp      e
        jr      nz,.sw1
        ld      a,h
        cp      d
        jr      z,.in
.sw1:
        IF PKSWL                        ; the routine: the swap as a loop, for its 128-byte chunk
        ld      c,4
1:      ld      a,(de)
        ld      b,(hl)
        ld      (hl),a
        ld      a,b
        ld      (de),a
        inc     l
        inc     e
        dec     c
        jr      nz,1B
        ELSE
        REPT    3                       ; swap the two 4-byte entries
        ld      a,(de)
        ld      b,(hl)
        ld      (hl),a
        ld      a,b
        ld      (de),a
        inc     l
        inc     e
        ENDR
        ld      a,(de)
        ld      b,(hl)
        ld      (hl),a
        ld      a,b
        ld      (de),a
        ENDIF
.in:
        ENDM
; PICKR: PICK as a routine for the root's sort. Out: Z if no move is left.
        MACRO   PICKR
PICK:   ld      hl,(MVCUR)
PKSWL   DEFL    1
        PICKB   PKGONE
PKSWL   DEFL    0
        or      h                       ; NZ (no move list in page 0)
        ret
PKGONE: xor     a
        ret
        ENDM

        IF FPST
; FPST: the kept passed-pawn terms of the path. PPLV counts the capture-or-pawn moves with a pawn in them since the
; search began, (PPSP) is the term of that level; a level from PPSN - 1 on uses the last place, which is stale again
; whenever it changes hands.
        MACRO   PPSTALE                 ; the current level's term is stale (clobbers HL)
        ld      hl,(PPSP)
        ld      (hl),0
        ENDM
        ELSE
        MACRO   PPSTALE                 ; A = 0
        ld      (PPOK),a
        ENDM
        ENDIF

        MACRO   HLASTB                  ; (HLAST's body: assembled in search.asm, or with FGAP before GCT, genc.asm)
        ld      a,(STM)
        add     a,a
        add     a,15
        ld      l,a
        ld      h,PLISTH
.hl1:   ld      a,(hl)
        cp      0CCh
        jr      nz,.hl2
        dec     l
        jr      .hl1
.hl2:   ld      l,a
        ld      h,BRDH
        ld      a,(hl)
        HROW
        ret
        ENDM
        MACRO   MVRESTB                 ; (MVREST's body: assembled in search.asm, or with FGAP before GCT, genc.asm)
        ld      hl,(MVCUR)
        ld      c,(hl)
        inc     l
        ld      b,(hl)
        ld      (MFROM),bc              ; MFROM, MTO
        ld      h,BRDH
        ld      l,b
        ld      a,(hl)
        ld      (MPC),a
        xor     a
        ld      (MFLAG),a
        ld      (MCAP),a
        ld      a,b
        ld      (MCSQ),a
        ret
        ENDM
        MACRO   RSORTB                  ; (RSORT's body: assembled in search.asm, or with FGAP before GCT, genc.asm)
        ld      hl,(RMLO)
        ld      (MVCUR),hl
        ld      hl,(RMHI)
        ld      (MVHI),hl
        xor     a
        ld      (INCHK),a
.rs1:   call    PICK
        ret     z
        call    NEXTMV
        jr      .rs1
        ENDM
