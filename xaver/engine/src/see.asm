;==============================================================================
; see.asm - static exchange evaluation (SEE) for the quiescence search
;
; The exchange values (Xaver: 1.6 % less time a node on the Z80, 2.0 % on the R800;
; adopted). Until then a
; subroutine SEEV returned SEEVAL[code AND 7]; SEELVA called it once per
; attacker it examined, and on the R800 the CALL/RET pair with its stack
; accesses cost more than the look-up (131 cycles a node of 6,087). The values
; now sit in SLT's free right half (SEEVS, 4108h-410Fh, copied there by INIT1):
; with H = BRDH and the code in A, "or 8 / ld l,a / inc h / ld a,(hl)" is 22 T
; on the Z80 (SEEV's call: 63 T) and 6 cycles plus one data wait on the R800.
; go d4: Z80 16,687 -> 16,421 T a node (-1.6 %), R800 6,087 -> 5,965 cycles a
; node (-2.0 %); the trees are unchanged.
;
; Purpose. Before the quiescence search spends a node on a capture of a
; defended piece by a more valuable one, SEE plays the whole exchange on the
; target square in its head and reports what the side to move would net.
; A negative result prunes the capture (QSPRN's rule 2 in search.asm).
;
; Lineage and measurement. The routine is CalcSim Chess C64's 6510 SEE carried over
; step for step on 11 Dec 2026. On the C64 it had won its self-play test at
; 15 s a move: +35.6 Elo (95 %: +20.9 to +50.5, 1,732 games), the first
; feature of LEO V. On the MSX it was kept only after the Z80 engine searched
; the same trees as the 6510 one: 36 positions to depth 4 (111,626 nodes) and
; 30 mate positions to depth 5 (157,116 nodes), move, score and node count
; equal. Because the trees are equal, the C64's Elo gain carries over.
;
; Algorithm. The swap algorithm with a gain list [1]: the least valuable
; attacker of each side captures in turn, and either side may stop when going
; on would lose. gain[d] is the value standing on the square minus gain[d-1];
; the list is then backed up from the end (SEEBK, see2.asm), each side taking
; the better of standing pat and capturing. Values in pawn units (SEEVAL: P 1,
; N 3, B 3, R 5, Q 9, K 40) keep every gain in 8 signed bits, as on the 6510.
;
; Why it fits the Z80. Taking each capturer off the board (BRD) uncovers the
; slider behind it, so x-rays need no extra code. The emptied squares and
; their pieces are pushed on the Z80 stack above a sentinel (80h, 0FFh) and
; popped back at the end: the 6510's 31-entry side table (SEESQ, SEEPC) is not
; needed, and its limit cannot bind (32 pieces at most, the victim is never
; emptied). BRD[0FFh] is an off-board byte that already holds 80h, so the
; sentinel restores itself. The running value on the square lives in IYL and
; the side in IYH, and SEELVA keeps its best value and square in IXH and IXL:
; IX and IY are free outside the move generator, and keeping them out of
; memory saves a load and a store per exchange step.
;
; Equality with the 6510. The same attacker order (PLIST slots 0-15 for White,
; 16-31 for Black, the first of the cheapest), the same 8-bit gain arithmetic,
; the same early stop and the same signed back-up; the Z80's P/V flag plays the
; part of the 6510's V. Pins and promotions are not seen, as on the 6510.
;
; Placement. The code sits in ZB2's page 0 after ZCE4 (core.asm, 3084h-30E4h);
; SEELVA and SEEATK fill GCT's alignment gap (see2.asm); SEEV and SEEVAL sit in
; tables.asm's padding. The cells are SEET 7230h, SEEP 7231h and the gain list
; SEEG 7240h-7260h: no byte of the 16 KB code area was spent on padding.
;
; SEE
;   In:       MVCUR -> the capture's move entry (from, to); STM, BRD, PLIST.
;   Out:      A = the exchange's net for the side to move, in pawn units;
;             S flag set if it is negative.
;   Keeps:    BRD (every emptied square restored before the return).
;   Clobbers: AF, BC, DE, HL, IX, IY.
;   Cycles:   one exchange step (.s1 to .s2 and back, SEELVA not counted)
;             costs 181 T-states on the MSX's Z80, M1 wait states included.
;             SEELVA's search for the cheapest attacker dominates the total.
;
; [1] Chess Programming Wiki, "SEE - The Swap Algorithm",
;     https://www.chessprogramming.org/SEE_-_The_Swap_Algorithm
;==============================================================================

        IF FSEE
        IF !FSEEF
SEEX:
        ENDIF
SEE:    ld      hl,(MVCUR)
        ld      c,(hl)                  ; C = from
        inc     l
        ld      a,(hl)                  ; to: the target
        ld      (SEET),a
        ld      l,a
        ld      h,BRDH
        ld      a,(hl)
        or      8                       ; SEEVS
        ld      l,a
        inc     h
        ld      a,(hl)
        ld      (SEEG),a                ; gain[0] = the victim
        ld      l,c
        ld      h,BRDH
        ld      b,(hl)                  ; B = the mover
        ld      (hl),0                  ; leaves its square
        ld      de,80FFh                ; the restore's sentinel
        push    de
        push    bc
        ld      a,b
        or      8                       ; SEEVS
        ld      l,a
        inc     h
        ld      a,(hl)
        ld      iyl,a                   ; SEECUR: the value now on the target
        ld      a,SEEG & 0FFh
        ld      (SEEP),a                ; -> gain[d], d = 0
        ld      a,(STM)
        ld      iyh,a                   ; the side (SEELVA flips it first)
.s1:    call    SEELVA                  ; C = the least valuable attacker's square, A = its value; NC: none
        jr      nc,.s3
        ld      b,a                     ; B = its value
        ld      hl,SEEP
        inc     (hl)
        ld      l,(hl)                  ; HL -> gain[d+1] (one page)
        dec     l
        ld      a,iyl
        sub     (hl)
        inc     l
        ld      (hl),a                  ; gain[d+1] = the value on the square - gain[d]
        IF FSGJ
        ld      a,b                     ; the other side takes the value now on the square: is it less than this gain?
        cp      (hl)
        jr      nc,.s2                  ; no (0 <= gain[d] <= B, the new d): go on
        bit     7,(hl)
        jr      z,.s3                   ; yes: he loses whether he takes or not
        ELSE
        or      a
        jp      p,.s2                   ; gain[d] >= 0 (the new d): go on
        ENDIF
        dec     l
        ld      a,(hl)                  ; gain[d-1] > 0 as well: no side wants to go on
        or      a
        jp      m,.s2
        jr      nz,.s3
.s2:    ld      iyl,b
        ld      l,c                     ; the capturer's square emptied
        ld      h,BRDH
        ld      b,(hl)
        ld      (hl),0
        push    bc
        jr      .s1
.s3:    ld      h,BRDH                  ; the board back, down to the sentinel
.s3b:   pop     de
        ld      l,e
        ld      (hl),d
        inc     e
        jr      nz,.s3b
        jp      SEEBK                   ; (see2.asm: the back-up)
        ENDIF
