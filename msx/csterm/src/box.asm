; JIS X 0208 row 8: the 32 box-drawing characters (2821h-2840h), drawn by this program. A font
; may lack them (the turbo R's kanji font holds other glyphs there), and lines drawn from one rule
; meet exactly at the edges of the 12 x 16 cells. Each character is the weight of its four arms:
; bits 7-6 up, 5-4 down, 3-2 left, 1-0 right; 0 none, 1 thin, 2 thick. A thin horizontal arm is
; line 7, a thick one lines 7 and 8; a thin vertical arm is pixel column 5, a thick one columns 5
; and 6. A left arm ends on the vertical line (column 5, or 6 where it is thick), an up arm on the
; horizontal one (line 7, or 8 where it is thick): every joint is closed and nothing sticks out.

box_arms:
        DB      05h,50h,11h,14h,44h,41h,51h,15h     ; ─ │ ┌ ┐ ┘ └ ├ ┬
        DB      54h,45h,55h,0Ah,0A0h,22h,28h,88h    ; ┤ ┴ ┼ ━ ┃ ┏ ┓ ┛
        DB      82h,0A2h,2Ah,0A8h,8Ah,0AAh,0A1h,1Ah ; ┗ ┣ ┳ ┫ ┻ ╋ ┠ ┯
        DB      0A4h,4Ah,5Ah,52h,25h,58h,85h,0A5h   ; ┨ ┷ ┿ ┝ ┰ ┥ ┸ ╂

; box_load: E = the JIS column (21h-40h) of row 8 -> kleft and kright as kanji_load leaves them.
box_load:
        LD      A,E
        SUB     21h
        LD      L,A
        LD      H,0
        LD      DE,box_arms
        ADD     HL,DE
        LD      A,(HL)
        LD      (box_g),A
        ; the heavier of the two horizontal arms, and of the two vertical ones
        LD      C,A
        AND     3
        LD      B,A
        LD      A,C
        RRCA
        RRCA
        AND     3
        CP      B
        JR      NC,.h1
        LD      A,B
.h1:    LD      (box_h),A
        LD      A,C
        RLCA
        RLCA
        AND     3
        LD      B,A
        LD      A,C
        RRCA
        RRCA
        RRCA
        RRCA
        AND     3
        CP      B
        JR      NC,.v1
        LD      A,B
.v1:    LD      (box_v),A
        LD      B,0                 ; r = 0..15
.row:   LD      HL,0
        ; the horizontal arms
        LD      A,(box_g)
        RRCA
        RRCA
        AND     3                   ; left
        CALL    .hrow
        JR      NC,.nl
        LD      A,(box_v)
        CP      2
        LD      A,H
        JR      Z,.lthick
        OR      0FCh                ; columns 0-5
        JR      .lset
.lthick:
        OR      0FEh                ; columns 0-6
.lset:  LD      H,A
.nl:    LD      A,(box_g)
        AND     3                   ; right
        CALL    .hrow
        JR      NC,.nr
        LD      A,H
        OR      07h                 ; columns 5-11
        LD      H,A
        LD      A,L
        OR      0F0h
        LD      L,A
.nr:    ; the vertical arms
        LD      A,(box_g)
        RLCA
        RLCA
        AND     3                   ; up: lines 0-7, or 0-8 to a thick horizontal line
        JR      Z,.nu
        LD      C,A
        LD      A,(box_h)
        CP      2
        LD      A,8
        JR      Z,.ulim
        LD      A,7
.ulim:  CP      B                   ; carry when B > the last line
        LD      A,C
        CALL    NC,.vcol
.nu:    LD      A,(box_g)
        RRCA
        RRCA
        RRCA
        RRCA
        AND     3                   ; down: lines 7-15
        JR      Z,.nd
        LD      C,A
        LD      A,B
        CP      7
        LD      A,C
        CALL    NC,.vcol
.nd:    ; HL = the line, pixel column 0 at bit 15: the left cell's 6 pixels, then the right's
        LD      A,H
        AND     0FCh
        LD      C,A                 ; left
        SRL     H
        RR      L
        SRL     H
        RR      L
        LD      A,L
        AND     0FCh
        LD      E,A                 ; right
        ; the destination: as kanji_load (r & 1 xor FIELD_SWAP the page, r >> 1 the line)
        LD      A,B
        AND     1
        XOR     FIELD_SWAP
        RLCA
        RLCA
        RLCA
        LD      D,A
        LD      A,B
        SRL     A
        ADD     A,D
        PUSH    BC
        LD      HL,kleft
        ADD     A,L
        LD      L,A
        JR      NC,.k1
        INC     H
.k1:    LD      (HL),C
        LD      BC,kright-kleft
        ADD     HL,BC
        LD      (HL),E
        POP     BC
        INC     B
        LD      A,B
        CP      16
        JP      NZ,.row
        RET
; .hrow: A = an arm's weight -> carry if line B is one of its lines (thin: 7; thick: 7, 8).
.hrow:  OR      A
        RET     Z
        LD      C,A
        LD      A,B
        CP      7
        JR      Z,.yes
        CP      8
        JR      NZ,.no
        LD      A,C
        CP      2
        JR      Z,.yes
.no:    OR      A
        RET
.yes:   SCF
        RET
; .vcol: A = a vertical arm's weight: its column(s) into HL.
.vcol:  CP      2
        LD      A,H
        JR      Z,.thick
        OR      04h                 ; column 5
        LD      H,A
        RET
.thick: OR      06h                 ; columns 5 and 6
        LD      H,A
        RET
