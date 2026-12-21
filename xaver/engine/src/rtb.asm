;==============================================================================
; rtb.asm - piece-square tables for the root's pawns and kings, the resident part (FRTB)
;
; FRTF (rtab.asm) puts three file terms into the value pages at the root. FRTB
; puts everything there that depends on one piece, its square, the root's pawns
; and the root's kings: nine table sets by the two kings' wings, and on top of
; them terms for files, pawn structure, passed pawns, outposts and bishops. The
; search pays nothing a node; the whole cost is the filling, once a THINK.
;
; The data (ten sets of 768 bytes) and the code that fills the pages do not fit
; the program window. They wait in a RAM bank (MACH 2) or a mapper segment
; (MACH 0) and come to the move stack, which is empty until GENLEG. This file
; is what has to stay: the key of the root (kings and pawns), which decides
; whether the pages already hold the right tables, and the copy routine.
;
; The fill itself: rtfill.asm, a program of its own. The program or the harness puts
; its image to RTSRC in bank RTBANK (MACH 2) or through ENG_DATA id 4 into the
; segment RTSEG (MACH 0) before the first THINK. Without a segment for it, on an
; MSX2 with 128 KB, RTSEG stays 0 and the pages keep the plain set: the search is
; then the build's without FRTB, node for node.
;==============================================================================
        ASSERT  MACH != 1, "rtb.asm: the 48K has no bank for the table sets"
        IF MACH = 2
RTBANK  EQU     ZXRAM + 3               ; bank 3
RTSRC   EQU     0C000h
        IF FSTK
RTBUF   EQU     TSTK - 80h              ; 64 bytes the copy passes through: below the small stack, which holds no more than an interrupt's
        ELSE                            ; pushes while a bank is in
RTBUF   EQU     7B00h                   ; the same in the low end of the engine's stack, unused at the root
        ENDIF
        ELSE
RTSRC   EQU     8000h
        ENDIF
RTNEW   EQU     MVSTK                   ; this root's key, laid out as RTKEY
RTTAB   EQU     MVSTK + 100h            ; rtfill.asm: one side's tables, 768 bytes
RTRUN   EQU     MVSTK + 400h            ; rtfill.asm: its code
RTBLKS  EQU     20 + 4 * FRTM           ; rtfill.asm's size in blocks of 64 bytes (FRTM: to MVLIM)
RTMOB   EQU     FRTM                    ; (for rtimage.py: whether the fill adds the reach)
RTVD8   EQU     FVD8                    ; (for rtimage.py: MAKE takes a move's step from one signed byte, so the image must pass tools/stepbound.py)
RTSETS  EQU     10                      ; 9 pairs of wings, and the plain set for end games
RTCODE  EQU     RTSRC + 768 * RTSETS
        ASSERT  (RTKEY & 1Fh) = 0 && (RTNEW & 0FFh) = 0

;------------------------------------------------------------------------------
; RTBSET - SETEND, then the tables and the scores for this root
;
;   Out:      ENDG; VT, VT2, RTKEY; SCORE, SCORE2 and the rest of CALCSC's cells.
;   Clobbers: every register but IY, the move stack.
;   Key:      +0 ENDG, +1 and +11h the white and the black king's square, +8 and +18h the
;             pawns by rank, bit = file. In an end game only +0 counts, the rest is 0.
;------------------------------------------------------------------------------
RTBSET: call    SETEND
        IF MACH = 0
        ld      c,a
        ld      a,(RTSEG)
        or      a
        jp      z,CALCSC                ; no table sets loaded
        ENDIF
        ld      hl,RTNEW
        ld      b,20h
.z:     ld      (hl),0
        inc     l
        djnz    .z
        ld      l,b
        IF MACH = 0
        ld      a,c
        ENDIF
        ld      (hl),a
        add     a,a
        jr      c,.cmp                  ; 80h: the end game's one set
        ld      de,PLIST
        ld      b,32
.p:     ld      a,(de)
        inc     e
        ld      l,a
        ld      h,BRDH                  ; (a captured slot's 0CCh reads the board's off-board 80h)
        ld      a,(hl)
        ld      c,a
        and     8
        add     a,a
        ld      h,a                     ; H = the colour's half of the key
        ld      a,c
        and     7
        cp      3
        jr      z,.king
        dec     a
        jr      nz,.next
        push    bc
        ld      a,l
        and     7
        ld      b,a
        inc     b
        ld      a,80h
.bit:   rlca
        djnz    .bit
        ld      c,a                     ; C = the file's bit
        ld      a,l
        rrca
        rrca
        rrca
        rrca
        and     7
        or      8
        or      h
        ld      l,a
        ld      h,RTNEW >> 8
        ld      a,(hl)
        or      c
        ld      (hl),a
        pop     bc
        jr      .next
.king:  ld      c,l
        ld      a,h
        inc     a
        ld      l,a
        ld      h,RTNEW >> 8
        ld      (hl),c
.next:  djnz    .p
.cmp:   ld      hl,RTNEW                ; the root whose tables the pages hold?
        ld      de,RTKEY
        ld      bc,2000h                ; C = 0 while equal
.c:     ld      a,(de)
        xor     (hl)
        or      c
        ld      c,a
        ld      a,(hl)
        ld      (de),a
        inc     l
        inc     e
        djnz    .c
        ld      a,c
        or      a
        jp      z,CALCSC
        ld      hl,RTCODE
        ld      de,RTRUN
        ld      b,RTBLKS
        call    RTCPY
        call    RTRUN
        jp      CALCSC

; RTCPY: B blocks of 64 bytes from HL in bank RTBANK to DE. HL, DE advance; clobbers AF, BC.
RTCPY:
        IF MACH = 2
.b:     push    bc
        push    de
        TSTKIN
        ld      a,RTBANK
        SEGOUT
        ld      de,RTBUF
        ld      bc,64
        ldir
        ld      a,ZXRAM
        SEGOUT
        TSTKOUT
        pop     de
        push    hl
        ld      hl,RTBUF
        ld      bc,64
        ldir
        pop     hl
        pop     bc
        djnz    .b
        ELSE
        ld      a,(RTSEG)
        SEGOUT                          ; (the table's routines select their own segment at every probe)
.b:     push    bc
        ld      bc,64
        ldir
        pop     bc
        djnz    .b
        ENDIF
        ret
