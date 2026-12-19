;==============================================================================
; kpk.asm - the bitbase for king and pawn against king (K+P v K)
;
; History. Added on 11 Dec 2026, the one engine feature the MSX has and the
; C64 does not: the C64 has no spare 24 KB, while an MSX2's memory mapper has
; free 16 KB segments. The tables are computed by retrograde analysis
; (engine/tools/kpkgen.py, 31 passes). Over all files they count 124,960 won
; positions with the pawn side to move and 97,604 with the defender to move,
; the same numbers H. G. Muller's generator reports [1]. Checked on the Z80:
; 20,000 random positions in every orientation, the evaluation exactly 0 for
; every draw and signed for the pawn side on every win; 20,000 searches at
; depth 2 and 2,000 at depth 4 whose root score agrees with the table. The
; first run of that check (300 positions) found 25 draws scored non-zero (the
; king-against-king leaf after the pawn's capture fell back to the kings'
; table values); fixed. Cost to the search when no table is loaded: one test
; in EVAL, +0.3 % time per node (11,262 -> 11,293 T on the bench of the day).
;
; Why it fits the machine. One probe is one OUT (FEh) to page in the table's
; segment, one byte read and one bit test: a few dozen T-states, cheaper than
; any evaluation term, so EVAL may ask it at every node of a K+P v K search.
;
; [1] H. G. Muller, KPK bitbase generator results, TalkChess forum, post
;     511771 (2013).
;
; Two tables of 98,304 bits from tools/kpkgen.py (own retrograde analysis):
; kpk-a.bin with the pawn side to move, kpk-d.bin with the defender to move,
; 12,288 bytes each, one mapper segment each (at 8000h). Normal form: the pawn
; side is "white" (a black pawn: ranks mirrored), the pawn on files a-d
; (files e-h: mirrored), squares 0-63 = 8 x rank + file. Bit set = the pawn
; side wins. The byte for pawn index p = 6 x file + rank - 1 (rank 1-6, 0-
; based), pawn-side king wk and defending king bk is at 8000h + p x 512 +
; wk x 8 + bk / 8, bit bk AND 7.
;
; Use. KPKSET (THINK) sets KPKON when the root is king and pawn against king
; and both tables are loaded (KPKOK = 3, ENG_DATA). EVAL then calls KPKEV:
; while the pawn is on the board the table decides: a draw scores 0, a win
; keeps the static score plus KPKW for the pawn side. After the pawn's
; capture, or an under-promotion to a knight or bishop, a draw (0); after a
; promotion to a queen or rook the normal EVAL. The gates never load the tables
; (KPKOK = 0 in the harness's RAM), so they stay node-identical.
;==============================================================================

KPKW    EQU 600                         ; a won KPK position: the bonus for the pawn side

;------------------------------------------------------------------------------
; KPKSET: KPKON = 1 when KPKOK = 3 and the only piece besides the kings is
; one pawn. Clobbers A, BC, HL.
;------------------------------------------------------------------------------
        MACRO   KPKSETB                 ; (KPKSET's body: assembled here, or with FCOLD in cold.asm)
        xor     a
        ld      (KPKON),a
        ld      a,(KPKOK)
        cp      3
        ret     nz
        call    KPKPWN
        cp      1                       ; one pawn
        IF FKPS
        jr      z,.kon
        ld      a,(PHASE)               ; (FKPS) a root of PHASE <= KPSPH: KPKON 2, KPKEV probes every
        cp      KPSPH + 1               ; K+P v K node of the search
        ret     nc
        ld      a,2
.kon:
        ELSE
        ret     nz
        ENDIF
        ld      (KPKON),a
        ret
        ENDM
        IF !FCOLD
KPKSET: KPKSETB
        ENDIF

;------------------------------------------------------------------------------
; KPKPWN: the pieces besides the kings. A = 0: none; A = 0FFh: two or more;
; else A = the type of the only one (1 pawn, 2 knight, 5 bishop, 6 rook, 7
; queen), HL = its board square (BRDH, L = the 0x88 square). Clobbers B, C.
;------------------------------------------------------------------------------
KPKPWN: ld      hl,PLIST
        ld      bc,0FF00h               ; B = 0FFh (none yet), C = the slot
.k1:    ld      a,l
        and     0Fh
        jr      z,.k3                   ; slots 0 and 16: the kings
        ld      a,(hl)
        cp      0CCh
        jr      z,.k3
        inc     b
        jr      nz,.many                ; a second piece
        ld      c,l
.k3:    inc     l
        ld      a,l
        cp      32
        jr      c,.k1
        ld      a,b
        inc     a
        ret     z                       ; none: A = 0
        ld      l,c
        ld      l,(hl)                  ; L = its square
        ld      h,BRDH
        ld      a,(hl)
        and     7                       ; A = its type
        ret
.many:  ld      a,0FFh
        ret

;------------------------------------------------------------------------------
; KPKEV: EVAL's tail under KPKON. DE = the static score for the side to move
; (unbiased). HL = 8000h + the value. Clobbers A, BC, DE.
;------------------------------------------------------------------------------
KPKEV:
        IF FKPS
; (FKPS, Xaver III.1) KPKON 2: the root is a small end game, not K+P v K; only a node that is K+P v K (PHASE 0:
; no piece; one pawn on the board) asks the table, every other node keeps its static score.
        ld      a,(KPKON)
        dec     a
        jr      z,.kp1                  ; KPKON 1: a K+P v K root, as before
        ld      a,(PHASE)
        or      a
        jr      nz,.kq
        ld      hl,EPCN+1
        ld      a,(hl)                  ; white's pawns
        ld      l,LOW (EPCN+9)
        add     a,(hl)                  ; + black's
        dec     a
        jr      z,.kp1
.kq:    ld      hl,8000h
        add     hl,de
        ret
.kp1:
        ENDIF
        push    de
        call    KPKPWN
        cp      1
        jr      z,.pawn
        cp      6                       ; (0, the pawn taken, K v K, is below 6 as well)
        jp      nc,.norm                ; a queen or rook from the pawn (or more pieces): the static score
        jp      .dr0                    ; K v K, or a knight or bishop: a draw
.pawn:
        ld      a,(hl)                  ; the pawn's code: colour bit 3
        and     8
        ld      b,a                     ; B = the pawn side's colour (0 / 8)
        ld      a,l
        call    SQ64F
        ld      c,a                     ; C = the pawn, 0-63 (ranks flipped for a black pawn)
        ld      a,b
        or      a
        ld      a,(PLIST)               ; the pawn side's king: slot 0 or 16
        ld      e,a
        ld      a,(PLIST+16)
        ld      d,a                     ; E = white king, D = black king
        jr      z,.w
        ld      a,e                     ; black pawn: swap the kings
        ld      e,d
        ld      d,a
.w:     ld      a,e
        call    SQ64F
        ld      e,a                     ; E = wk (the pawn side's king)
        ld      a,d
        call    SQ64F
        ld      d,a                     ; D = bk
        ld      a,c                     ; files e-h: mirror all three
        and     4
        jr      z,.m0
        ld      a,c
        xor     7
        ld      c,a
        ld      a,e
        xor     7
        ld      e,a
        ld      a,d
        xor     7
        ld      d,a
.m0:    ld      a,(STM)                 ; the table: the pawn side to move?
        cp      b
        ld      a,(KPKSA)
        jr      z,.m1
        ld      a,(KPKSD)
.m1:    SEGOUT                          ; (TTFIND maps the table's own segment again)
        ld      a,c                     ; p = 6 x file + rank - 1
        and     7
        ld      l,a
        add     a,a
        add     a,l
        add     a,a                     ; 6 x file
        ld      l,a
        ld      a,c
        rrca
        rrca
        rrca
        and     7
        dec     a
        add     a,l                     ; p (0-23)
        add     a,a                     ; p x 2 = the high byte of p x 512
        add     a,80h
        ld      h,a
        ld      a,e                     ; + wk x 8 (0-504)
        rlca
        rlca
        rlca
        ld      l,a
        and     7
        add     a,h
        ld      h,a
        ld      a,l
        and     0F8h
        ld      l,a
        ld      a,d                     ; + bk / 8
        rrca
        rrca
        rrca
        and     7
        or      l
        ld      l,a
        ld      a,d
        and     7
        ld      c,a                     ; the bit: bk AND 7
        ld      a,(hl)
        inc     c
.m2:    rrca
        dec     c
        jr      nz,.m2                  ; CY = the bit
        pop     de
        jr      nc,.draw
        ld      hl,KPKW                 ; won: + KPKW for the pawn side
        ld      a,(STM)
        cp      b
        jr      z,.m3
        ld      hl,-KPKW
.m3:    add     hl,de
        ld      de,8000h
        add     hl,de
        ret
.dr0:   pop     de
.draw:  ld      hl,8000h
        ret
.norm:  pop     de
        ld      hl,8000h
        add     hl,de
        ret

; SQ64: A = a 0x88 square -> 8 x rank + file
; SQ64F: SQ64, the ranks flipped (XOR 38h) when B bit 3 (a black pawn's side)
SQ64F:  call    SQ64
        bit     3,b
        ret     z
        xor     38h
        ret
; SQ64: a 0x88 square in A to its 0-63 index, 8 x rank + file (the bitbase's
; numbering).
SQ64:   push    bc
        ld      c,a
        and     70h
        rrca
        ld      b,a
        ld      a,c
        and     7
        or      b
        pop     bc
        ret
