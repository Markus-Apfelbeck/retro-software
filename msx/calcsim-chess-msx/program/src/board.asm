;==============================================================================
; board.asm - the board: squares, pieces, marks
;
; Purpose. Draws the 8 x 8 board and keeps it in step with the game. Squares
; are numbered 0-63 (rank x 8 + file, a1 = 0); the engine's 0x88 square is
; rank x 16 + file. A square is 40 x 20 pixels, which SCREEN 7's half-wide
; pixels show as a square.
;
; Only what changed is drawn. Each square is drawn from what it should show
; (WANTP: the piece, WANTF: the marks) only when that differs from what was
; drawn (SHADP, SHADF). After a move typically four squares change (the two
; squares of the move and last move's brackets), so a reply costs a handful
; of VDP commands, never a full redraw; this is how the program keeps its
; screen out of the search's way ("strength before comfort", main.asm).
;
; Lineage of the look: CalcSim Chess C64 LEO II's scheme A on the C64 (white and orange
; squares in a brown frame, bold pieces, light-blue last-move brackets, green
; hint brackets). New on the MSX: legal-target dots, the selected square's
; colour, the keyboard cursor, the check frame and the turned board (F3).
;
; Marks (WANTF bits): 0 last move (light-blue corner brackets), 1 hint (green
; brackets), 2 legal target (green dot; corner blocks on a capture), 3 the
; selected piece (its square in C_SEL), 4 the keyboard cursor (a blue frame),
; 5 a king in check (red frame).
;==============================================================================

MK_LAST EQU 01h
MK_HINT EQU 02h
MK_DOT  EQU 04h
MK_SEL  EQU 08h
MK_CUR  EQU 10h
MK_CHK  EQU 20h

;------------------------------------------------------------------------------
; SQXY: HL = x, DE = y of square A (0-63), with the board turned if FLIP.
; B = file, C = rank afterwards.
;   Clobbers: AF, BC, DE, HL.
;------------------------------------------------------------------------------
SQXY:   ld      b,a
        and     7
        ld      c,a                     ; file
        ld      a,b
        rrca
        rrca
        rrca
        and     7
        ld      b,c
        ld      c,a                     ; B = file, C = rank
        ld      a,(FLIP)
        or      a
        ld      a,b                     ; column
        jr      z,.f1
        cpl                             ; turned: file 7 - f (CPL on 3 bits)
        and     7
.f1:    ld      hl,L_BX
        ld      de,L_SQW
        or      a
        jr      z,.f3
.f2:    add     hl,de                   ; x = L_BX + column x 40 by addition: at most 7 rounds
        dec     a
        jr      nz,.f2
.f3:    ld      a,(FLIP)
        or      a
        ld      a,c                     ; row = 7 - rank, or rank when turned
        jr      nz,.f4
        cpl                             ; unturned: rank 8 at the top, so row = 7 - rank
        and     7
.f4:    push    hl
        ld      hl,L_BY
        ld      de,L_SQH
        or      a
        jr      z,.f6
.f5:    add     hl,de                   ; y = L_BY + row x 20
        dec     a
        jr      nz,.f5
.f6:    ex      de,hl
        pop     hl
        ret

; SQ88: A = the engine square of square A (0-63)
;   Clobbers: AF.
SQ88:   push    bc
        ld      b,a
        and     7
        ld      c,a
        ld      a,b
        and     38h                     ; 0-63 -> 0x88: the rank (bits 3-5) moves to bits 4-6
        add     a,a
        or      c
        pop     bc
        ret
; SQ64: A = square 0-63 of engine square A
;   Clobbers: AF.
SQ64:   push    bc
        ld      b,a
        and     7
        ld      c,a
        ld      a,b
        and     70h
        rrca                            ; 0x88 -> 0-63: the rank back down one bit
        or      c
        pop     bc
        ret

;------------------------------------------------------------------------------
; DRAWSQ: draw square A from WANTP / WANTF.
;   Clobbers: AF, BC, DE, HL, IX, IY.
;------------------------------------------------------------------------------
DRAWSQ: ld      (DSQ),a
        call    SQXY                    ; HL, DE; B file, C rank
        ld      (DSX),hl
        ld      (DSY),de
        ld      a,b
        add     a,c
        and     1                       ; a1 (file + rank even) is dark, as on every board
        ld      a,C_DARK
        jr      z,.c1
        ld      a,C_LIGHT
.c1:    ld      b,a
        call    .flags
        bit     3,a                     ; the selected piece's square takes its own colour
        jr      z,.c2
        ld      b,C_SEL
.c2:    ld      a,b
        ld      (FCOL),a
        ld      bc,L_SQW
        ld      a,L_SQH
        call    FILLH                   ; one HMMV for the whole 40 x 20 square
        call    .piece
        or      a
        jr      z,.np
        call    PIDX                    ; atlas x into IX
        ld      iy,L_ATLAS_Y            ; the piece from the atlas in VRAM page 1, by LMMM with
        ld      hl,(DSX)
        ld      de,(DSY)
        ld      bc,L_SQW
        ld      a,L_SQH
        call    COPYT                   ; TIMP: colour 0 of the atlas lets the square show through
.np:    call    .flags
        bit     0,a                     ; the marks on top, in a fixed order: last move, hint,
        jr      z,.m1
        ld      a,C_LBLUE
        call    BRACK
.m1:    call    .flags                  ; legal target, cursor, check
        bit     1,a
        jr      z,.m2
        ld      a,C_GREEN
        call    BRACK
.m2:    call    .flags
        bit     2,a
        jr      z,.m3
        call    .piece
        or      a
        jr      z,.dot
        ld      a,C_GREEN               ; a capture: four corner blocks
        call    CORNERS
        jr      .m3
.dot:   ld      a,C_GREEN
        ld      (FCOL),a
        ld      hl,(DSX)
        ld      de,16                   ; a dot of 8 x 4 pixels in the square's middle
        add     hl,de
        ld      de,(DSY)
        ld      a,e
        add     a,8
        ld      e,a
        ld      bc,8
        ld      a,4
        call    FILLH
.m3:    call    .flags
        bit     4,a                     ; the cursor frame only when the keyboard cursor is shown
        jr      z,.m4
        ld      a,C_CURSOR
        call    FRAME
.m4:    call    .flags
        bit     5,a
        ret     z
        ld      a,C_RED
        jp      FRAME
.flags: push    hl
        ld      hl,WANTF
        jr      .get
.piece: push    hl
        ld      hl,WANTP
.get:   ld      a,(DSQ)
        add     a,l
        ld      l,a
        jr      nc,.g1
        inc     h
.g1:    ld      a,(hl)
        pop     hl
        ret
DSQ:    DB      0
DSX:    DW      0
DSY:    DW      0

; PIDX: IX = the atlas x of engine piece code A
;   Clobbers: AF, IX.
PIDX:   push    hl
        push    de
        ld      e,a
        and     7
        ld      hl,PTYPIX
        add     a,l
        ld      l,a
        jr      nc,.p1
        inc     h
.p1:    ld      a,(hl)                  ; 0-5
        bit     3,e                     ; black pieces: the second row of six in the atlas
        jr      z,.p2
        add     a,6
.p2:    ld      l,a                     ; HL = shape x 40: (x 8) + (x 32)
        ld      h,0
        add     hl,hl
        add     hl,hl
        add     hl,hl
        ld      d,h
        ld      e,l
        add     hl,hl
        add     hl,hl
        add     hl,de
        push    hl
        pop     ix
        pop     de
        pop     hl
        ret
; engine piece type (1 P, 2 N, 3 K, 5 B, 6 R, 7 Q) -> atlas shape (K Q R B N P)
PTYPIX: DB      0, 5, 4, 0, 0, 3, 2, 1

; BRACK: corner brackets in colour A on square (DSX, DSY)
;   Clobbers: AF, BC, DE, HL, IX.
BRACK:  ld      (FCOL),a
        ld      ix,BRTAB
        ld      b,8
.b:     push    bc
        call    RECTIX
        pop     bc
        djnz    .b
        ret
; CORNERS: four corner blocks (8 x 4)
;   Clobbers: AF, BC, DE, HL, IX.
CORNERS:
        ld      (FCOL),a
        ld      ix,CNTAB
        ld      b,4
        jr      .b0
.b0:    push    bc
        call    RECTIX
        pop     bc
        djnz    .b0
        ret
; FRAME: a 2-row, 4-pixel frame round the square
;   Clobbers: AF, BC, DE, HL, IX.
FRAME:  ld      (FCOL),a
        ld      ix,FRTAB
        ld      b,4                     ; four bars: top, bottom, left, right
.f:     push    bc
        call    RECTIX
        pop     bc
        djnz    .f
        ret
; RECTIX: fill the rectangle (dx, dy, w, h) at IX relative to (DSX, DSY); IX += 4
;   Clobbers: AF, BC, DE, HL, IX.
RECTIX: ld      hl,(DSX)
        ld      e,(ix+0)                ; a table entry: x offset, y offset, width, height
        ld      d,0
        add     hl,de
        ld      de,(DSY)
        ld      a,(ix+1)
        add     a,e
        ld      e,a
        ld      c,(ix+2)
        ld      b,0
        ld      a,(ix+3)
        inc     ix
        inc     ix
        inc     ix
        inc     ix
        jp      FILLH
; the marks as rectangles (x, y, width, height in the square): brackets at the corners, corner blocks, the frame
BRTAB:  DB      0, 0, 8, 2,   0, 0, 4, 6
        DB      32, 0, 8, 2,  36, 0, 4, 6
        DB      0, 18, 8, 2,  0, 14, 4, 6
        DB      32, 18, 8, 2, 36, 14, 4, 6
CNTAB:  DB      0, 0, 8, 4,   32, 0, 8, 4,  0, 16, 8, 4,  32, 16, 8, 4
FRTAB:  DB      0, 0, 40, 2,  0, 18, 40, 2,  0, 0, 4, 20,  36, 0, 4, 20

;------------------------------------------------------------------------------
; BUILDW: what every square should show, from the engine's board and the interface's state.
;   Clobbers: AF, BC, HL.
;------------------------------------------------------------------------------
BUILDW: ld      c,0                     ; each square: the piece from the mirror of the engine's
.s:     ld      a,c
        call    SQ88
        ld      l,a
        ld      h,HIGH E_BRD
        ld      a,(hl)                  ; board (UBRD, kept by EBSYNC), never from engine RAM
        ld      hl,WANTP
        ld      b,0
        add     hl,bc
        ld      (hl),a
        ld      hl,DOTS                 ; legal-target dot
        add     hl,bc
        ld      a,(hl)
        or      a
        jr      z,.s1
        ld      a,MK_DOT
.s1:    ld      hl,WANTF
        add     hl,bc
        ld      (hl),a
        inc     c
        ld      a,c
        cp      64
        jr      nz,.s
        ld      a,(LASTF)               ; then the marks, ORed in: a square can carry several
        ld      b,MK_LAST
        call    .mark
        ld      a,(LASTT)
        call    .mark
        ld      a,(HINTF)
        ld      b,MK_HINT
        call    .mark
        ld      a,(HINTT)
        call    .mark
        ld      a,(SELSQ)
        ld      b,MK_SEL
        call    .mark
        ld      a,(CURV)
        or      a
        jr      z,.nc
        ld      a,(CURSQ)
        ld      b,MK_CUR
        call    .mark
.nc:    ld      a,(CHKSQ)
        ld      b,MK_CHK
.mark:  cp      64                      ; 0FFh (or any value >= 64): no mark
        ret     nc
        ld      hl,WANTF
        add     a,l
        ld      l,a
        jr      nc,.m1
        inc     h
.m1:    ld      a,(hl)
        or      b
        ld      (hl),a
        ret
CHKSQ:  DB      0FFh                    ; square of a king in check, 0FFh none

; REFRESH: draw every square that changed
;   Clobbers: AF, BC, DE, HL, IX, IY.
REFRESH:
        ld      a,(DRAGON)              ; a dragged piece: off the board for the drawing
        or      a
        jr      z,REFR0
        call    GLREST
        call    REFR0
        jp      GLPUT
; REFR0: REFRESH's work without the glide's save and restore: the wanted picture
; (BUILDW), the square of a piece in flight left empty, then every changed
; square drawn.
REFR0:  call    BUILDW
        ld      a,(GLHIDE)              ; a piece in flight is drawn by the glide, not on its square
        cp      64
        jr      nc,.h
        ld      hl,WANTP
        add     a,l
        ld      l,a
        jr      nc,.h0
        inc     h
.h0:    ld      (hl),0
.h:
        ld      c,0
.r:     ld      b,0                     ; draw only where WANTP/WANTF differ from SHADP/SHADF,
        ld      hl,WANTP                ; what is on the screen: a move redraws a handful of
        add     hl,bc                   ; squares, never 64
        ld      a,(hl)
        ld      hl,SHADP
        add     hl,bc
        cp      (hl)
        jr      nz,.draw
        ld      hl,WANTF
        add     hl,bc
        ld      a,(hl)
        ld      hl,SHADF
        add     hl,bc
        cp      (hl)
        jr      z,.next
.draw:  push    bc
        ld      a,c
        call    DRAWSQ                  ; then remember what is now on the screen
        pop     bc
        ld      b,0
        ld      hl,WANTP
        add     hl,bc
        ld      a,(hl)
        ld      hl,SHADP
        add     hl,bc
        ld      (hl),a
        ld      hl,WANTF
        add     hl,bc
        ld      a,(hl)
        ld      hl,SHADF
        add     hl,bc
        ld      (hl),a
.next:  inc     c
        ld      a,c
        cp      64
        jr      nz,.r
        ret

; UNDRAWN: forget what was drawn (the next REFRESH draws every square)
;   Clobbers: B, HL.
UNDRAWN:
        ld      hl,SHADP
        ld      b,128                   ; SHADP and SHADF are adjacent
.u:     ld      (hl),0FFh               ; 0FFh matches no piece code and no mark set
        inc     hl
        djnz    .u
        ret

;------------------------------------------------------------------------------
; LABELS: the rank digits and file letters in the frame (turned with FLIP).
;   Clobbers: AF, BC, DE, HL, IX.
;------------------------------------------------------------------------------
LABELS: ld      a,C_WHITE
        ld      (TINK),a
        ld      a,C_FRAME
        ld      (TPAP),a
        ld      c,0                     ; rank digits
.r:     push    bc
        ld      a,c
        rlca
        rlca
        rlca                            ; square of (a, rank c)
        call    SQXY
        ld      a,e
        add     a,5
        ld      e,a
        ld      a,c
        add     a,'1'
        ld      (LBSTR),a
        ld      hl,LBSTR
        ld      bc,L_RANKX
        ld      ix,12
        ld      a,11
        call    TCENT
        pop     bc
        inc     c
        ld      a,c
        cp      8
        jr      nz,.r
        xor     a                       ; file letters
.f:     ld      (LBF),a
        call    SQXY
        ld      b,h
        ld      c,l
        ld      de,L_FILEY
        ld      a,(LBF)
        add     a,'a'
        ld      (LBSTR),a
        ld      hl,LBSTR
        ld      ix,L_SQW
        ld      a,11
        call    TCENT
        ld      a,(LBF)
        inc     a
        cp      8
        jr      nz,.f
        ret
LBF:    DB      0
LBSTR:  DB      0, 0
