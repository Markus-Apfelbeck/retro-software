;==============================================================================
; net.asm - FNET: a small residual network on top of the hand evaluation
;
; What it is. EVAL's hand-written score (material, the tapered piece-square
; tables, the end-game terms) gets one more term, the value n of a network
; with 768 piece-square inputs, H = 8 hidden units and one output, trained on
; positions of the engine's own games against Stockfish 19's evaluations and
; the game results (Stockfish as a black-box teacher), and only on what the
; hand evaluation misses: the residual. The inputs are the classic incremental
; network's (Nasu 2018 [1]): a move changes two to four of them, so each
; hidden unit's sum (the accumulator) is kept up to date by MAKE instead of
; being recomputed.
;
; No multiply. The Z80 has none. The first layer only adds weight rows. The
; output layer would multiply each unit's clipped activation by its output
; weight; here the two are folded into one table per unit, indexed by the
; accumulator's low byte: U_i[c] = round(v_i min(c, 127) / 127) + 128, so the
; activation's clip at 127 is in the table and the output is eight table reads
; and byte adds, whatever the activation's shape.
;
; The integer form (nnue/hybrid.py trains it, tools/netref.py computes it the
; same way): weights and biases int16 at 127 per 1.0; a_i = b_i + the sum of
; the active rows' entries i (int16, wrapping: the sum is exact while the true
; value fits); c_i = a_i clamped to 0 .. 255 (the high byte 0: the low byte;
; below 0: 0; above 255: 255); n = b2 + sum (U_i[c_i] - 128). n is from
; white's view and is added at EVHM, before the 50-move pressure and the
; side's sign.
;
; Where it lives. Everything of the network sits in one mapper segment of its
; own, the code included, so the program area below 3000h pays only for the
; hooks (about 50 bytes in api.asm, makemove.asm and search.asm). The segment
; is mapped into page 2 by the hooks' stubs on every MAKE and EVAL of a search
; (one OUT); the table, the bitbase and the book map their own segments at
; each use, so nothing else assumes what page 2 holds.
;   8000h-83FFh  the accumulator stack: the accumulator of the position after
;                the undo record at UNDOP is at UNDOP + NETOFS (64 slots of 16
;                bytes: unit i's low byte at +2i, high at +2i+1). A child's
;                slot is its parent's plus 16, so UNMAKE costs nothing and a
;                null move (no record) shares its parent's slot.
;   8400h-87FFh  this code and the biases
;   8800h-BFFFh  the weight rows: type t (code AND 7: P 1, N 2, K 3, B 5,
;                R 6, Q 7) at 8000h + 800h t, row x = the 0x88 square OR 8 for
;                a black piece (the 0x88 board's unused bit 3 holds the colour,
;                so 128 rows a type fill 2 KB with no hole), 16 bytes a row
;   A000h-A7FFh  type 4 (no such piece): the output tables, unit i in page
;                0A0h + i, U_i[c] at c
; The segment: below 8 engine segments the table gives the upper half of its
; share (SEGDIV, FNETS), from 8 up the network takes ESEGL[ETTN + 2].
;
; Loading (measurement builds). The engine file carries the segment's image
; at 8000h-BFFFh, so a loader that reads the file from 0100h up leaves it in
; the program's page 2; ENG_INIT's NETBOOT copies it into the network's
; segment. A release would load it with ENG_DATA like the bitbase.
;
; [1] Y. Nasu, "Efficiently Updatable Neural-Network-based Evaluation
;     Functions for Computer Shogi", 2018.
;==============================================================================

NETOFS  EQU     8000h - UNDO            ; the slot of UNDOP's position
NETTP   EQU     0A0h                    ; the output tables' first page
NETCPR  EQU     MVSTK                   ; NETBOOT's copy loop runs here (free at ENG_INIT)
NETBUF  EQU     MVSTK + 100h            ; and bounces 256 bytes at a time here

        ORG     8400h
NETCODE:
;------------------------------------------------------------------------------
; NETBOOT - at ENG_INIT, after SEGDIV, with the program's segment (UISEG) in
; page 2 holding this image: choose the network's segment (NETSEG; 0 = none),
; copy the image there, and give page 2 back to the program.
;   In: ESEGN > 0.   Clobbers: AF, BC, DE, HL.
;------------------------------------------------------------------------------
NETBOOT:
        ld      a,(ESEGN)
        cp      8
        jr      nc,.big
        ld      a,(ETTN)                ; below 8: the table's upper half
        cp      2
        ret     c                       ; a 1-segment table: no room
        ld      hl,TTSM
        srl     (hl)
        dec     a                       ; ESEGL[ETTN - 1]
        jr      .seg
.big:   ld      a,(ETTN)                ; from 8 up: ESEGL[ETTN + 2]
        add     a,2
.seg:   add     a,ESEGL & 0FFh
        ld      l,a
        ld      h,ESEGL >> 8
        ld      a,(hl)
        ld      (NETSEG),a
        ld      hl,NETCPY               ; the copy loop must run outside page 2
        ld      de,NETCPR
        ld      bc,NETCPE - NETCPY
        ldir
        jp      NETCPR
NETCPY: ld      hl,8000h                ; (position-independent: runs at NETCPR)
.l:     ld      a,(UISEG)
        out     (0FEh),a
        push    hl
        ld      de,NETBUF
        ld      bc,256
        ldir
        ld      a,(NETSEG)
        out     (0FEh),a
        pop     de
        push    de
        ld      hl,NETBUF
        ld      bc,256
        ldir
        pop     hl
        inc     h
        ld      a,h
        cp      0C0h
        jr      nz,.l
        ld      a,(UISEG)
        out     (0FEh),a
        ret
NETCPE:

;------------------------------------------------------------------------------
; NETROW - HL = the weight row of piece code A on 0x88 square L.
;   Clobbers: AF.  About 100 T with the call.
;------------------------------------------------------------------------------
        MACRO   NETROWM                 ; (inline NETROW)
        ld      h,a
        and     8
        or      l
        rlca
        rlca
        rlca
        rlca
        ld      l,a
        ld      a,h
        and     7
        rlca
        rlca
        rlca
        or      80h
        ld      h,a
        ld      a,l
        and     0Fh
        or      h
        ld      h,a
        ld      a,l
        and     0F0h
        ld      l,a
        ENDM
NETROW: ld      h,a                     ; H = the code
        and     8
        or      l                       ; x = square OR colour (0 .. 7Fh)
        rlca
        rlca
        rlca
        rlca
        ld      l,a                     ; L = x rotated: x >> 4 low, x << 4 high
        ld      a,h
        and     7
        rlca
        rlca
        rlca
        or      80h
        ld      h,a                     ; 80h + 8 x type
        ld      a,l
        and     0Fh
        or      h
        ld      h,a
        ld      a,l
        and     0F0h
        ld      l,a
        ret

;------------------------------------------------------------------------------
; The accumulator passes, unrolled: HL = a row (16-byte aligned), DE = a slot
; (16-byte aligned, kept), BC = the parent's slot (NETCSUB).
;   NETADD  (DE) += row     68 T a unit
;   NETSUB  (DE) -= row
;   NETCSUB (DE) = (BC) - row (the parent's copy and the first column in one
;           pass, 78 T a unit)
;   Clobbers: AF, L (HL advanced), C (NETCSUB).
;------------------------------------------------------------------------------
        MACRO   NETU op1, op2
        ld      a,(de)
        op1     (hl)
        ld      (de),a
        inc     e
        inc     l
        ld      a,(de)
        op2     (hl)
        ld      (de),a
        inc     e
        inc     l
        ENDM
NETADD: REPT    8
        NETU    <add a,>, <adc a,>
        ENDR
        jr      NETDE
NETSUB: REPT    8
        NETU    sub, <sbc a,>
        ENDR
NETDE:  ld      a,e                     ; DE back to the slot's start
        sub     16
        ld      e,a
        ret
NETCSUB:
        REPT    8
        ld      a,(bc)
        sub     (hl)
        ld      (de),a
        inc     c
        inc     e
        inc     l
        ld      a,(bc)
        sbc     a,(hl)
        ld      (de),a
        inc     c
        inc     e
        inc     l
        ENDR
        jr      NETDE

;------------------------------------------------------------------------------
; NETMK - MAKE's tail (MAKE and MAKEQ, not the null move), with the network's
; segment in page 2: the child's accumulator from the parent's.
;   In:   MFROM, MTO, the board after the move; IXL = the flag, IXH = the
;         mover, IYH = the victim (0: none), IYL = the victim's square (as
;         MKCORE leaves them); UNDOP past the new record.
;   Out:  the slot at UNDOP + NETOFS.   Clobbers: AF, BC, DE, HL.
;   Columns: the mover leaves 'from' (with the parent's copy), the piece on
;   'to' arrives (the promoted piece after a promotion), the victim leaves its
;   square (e.p. included), castling moves the rook.
;------------------------------------------------------------------------------
NETMK:  ld      hl,(UNDOP)
        ld      de,NETOFS - 16
        add     hl,de
        ld      b,h                     ; BC = the parent's slot
        ld      c,l
        ld      de,16
        add     hl,de
        ex      de,hl                   ; DE = the child's
        ld      a,(MFROM)
        ld      l,a
        ld      a,ixh
        NETROWM
        call    NETCSUB
        ld      a,(MTO)
        ld      l,a
        ld      h,BRDH
        ld      a,(hl)
        NETROWM
        call    NETADD
        ld      a,iyh
        or      a
        jr      z,.cast
        ld      a,iyl
        ld      l,a
        ld      a,iyh
        NETROWM
        call    NETSUB
.cast:  ld      a,ixl
        and     40h
        ret     z
        ld      a,(MTO)                 ; castling: O-O h -> f (to + 1 -> to - 1),
        ld      c,a                     ; O-O-O a -> d (to - 2 -> to + 1)
        and     0Fh
        cp      6
        ld      a,c
        jr      nz,.q
        inc     a
        ld      b,a                     ; B = the rook's 'from'
        sub     2
        jr      .r
.q:     sub     2
        ld      b,a
        add     a,3
.r:     ld      c,a                     ; C = its 'to'
        ld      a,ixh
        and     8
        or      6                       ; the rook of the mover's colour
        push    af
        ld      l,b
        call    NETROW
        call    NETSUB
        pop     af
        ld      l,c
        call    NETROW
        jp      NETADD

;------------------------------------------------------------------------------
; NETINI - THINK's root: the slot at UNDOP + NETOFS from the board, biases
; plus the row of every piece in PLIST. NETON is set by the stub.
;   Clobbers: AF, BC, DE, HL.
;------------------------------------------------------------------------------
NETINI: ld      hl,(UNDOP)
        ld      de,NETOFS
        add     hl,de
        ex      de,hl                   ; DE = the slot
        push    de
        ld      hl,NETB1
        ld      bc,16
        ldir                            ; (DE may cross into the next page)
        pop     de
        ld      c,0                     ; C = the piece-list slot
.p:     ld      h,PLISTH
        ld      l,c
        ld      a,(hl)
        cp      0CCh
        jr      z,.n                    ; captured
        ld      l,a
        ld      h,BRDH
        ld      a,(hl)
        push    bc
        call    NETROW
        call    NETADD
        pop     bc
.n:     inc     c
        bit     5,c
        jr      z,.p
        ret

;------------------------------------------------------------------------------
; NETEV - EVAL at EVHM: DE += n (white's view) from the slot at UNDOP +
; NETOFS. Clobbers: AF, BC, HL.
;------------------------------------------------------------------------------
        MACRO   NETO i
        ld      a,(de)                  ; a_i low
        ld      l,a
        inc     e
        ld      a,(de)                  ; a_i high
        inc     e
        or      a
        jr      z,.lk                   ; 0 .. 255: the low byte
        ld      l,0
        jp      m,.lk                   ; below 0: 0
        ld      l,255                   ; above 255: 255
.lk:    ld      h,NETTP + i
        ld      a,(hl)
        add     a,c
        ld      c,a
        jr      nc,.nx
        inc     b
.nx:
        ENDM
NETEV:
        IF FNBAL
; FNBAL (XAVER-NN, the near-balance gate, here in the network's segment for code room): DE = the hand evaluation,
; white's view; |DE| > FNBAL returns it unchanged.
        ld      hl,FNBAL
        add     hl,de
        bit     7,h
        ret     nz                      ; DE < -FNBAL
        ld      hl,FNBAL
        or      a
        sbc     hl,de
        bit     7,h
        ret     nz                      ; DE > FNBAL
        ENDIF
        push    de
        ld      hl,(UNDOP)
        ld      de,NETOFS
        add     hl,de
        ex      de,hl                   ; DE = the slot
        ld      bc,0                    ; BC = the sum of the U_i
        NETO    0
        NETO    1
        NETO    2
        NETO    3
        NETO    4
        NETO    5
        NETO    6
        NETO    7
        ld      hl,(NETB2)              ; b2 - 8 x 128
        add     hl,bc
        IF FNCLIP
; FNCLIP (XAVER-NN screening, 19 Dec 2026): n clipped to -FNCLIP .. +FNCLIP (1 <= FNCLIP <= 127), so the network can
; move a score by at most that much and every decision of the search far from a threshold stays the hand evaluation's.
        ld      a,h
        or      a
        jp      m,.ncn
        jr      nz,.ncp                 ; n >= 256
        ld      a,l
        cp      FNCLIP + 1
        jr      c,.nco
.ncp:   ld      hl,FNCLIP
        jr      .nco
.ncn:   inc     a                       ; H = FFh: -256 < n < 0
        jr      nz,.ncm
        ld      a,l
        cp      256 - FNCLIP
        jr      nc,.nco
.ncm:   ld      hl,-FNCLIP
.nco:
        ENDIF
        pop     de
        add     hl,de
        ex      de,hl
        ret

NETB1:  INCLUDE "net-b.asm"             ; the biases (8 DW) and NETB2 (DW), from tools/netimg.py
NETCEND:
        ASSERT  NETCEND <= 8800h, "the network's code overflows 8400h-87FFh"
        DISPLAY "network code ", /H, NETCODE, "-", /H, NETCEND

        INCLUDE "net-w.asm"             ; the rows and the output tables (ORG'd), from tools/netimg.py
