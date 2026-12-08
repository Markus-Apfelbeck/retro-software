; The language's directives and expressions, for the cross-check with the TS implementation.
SIZE    EQU     last-start
TWICE   =       SIZE*2
        ORG     8000h
start:  JP      main
        DB      10, 0x1F, $2e, 3Fh, 0FFh, %1010, 0b11, 101b, 'A', "B", 0
        DB      1+2*3, (1+2)*3, 7-2-1, 17/5, 17%5, -3+5, 1<<4|1, 6&3^1, ~0&15, !0, !5
        DB      1<2, 2<=2, 3>4, 4>=5, 5==5, 5!=5, 1&&0, 1||0, 2=2
        DB      LOW(1234h), HIGH(1234h), low(-1), HIGH(-2)
        DW      $, $+1, -2, TWICE
        DB      "Hi, ;there",13,'x','ab',"q"+1, "a\"b\n\x7f\\"
        DEFB    1
        DEFM    "msg"
        DEFW    start
main:   LD      A,(5)
        LD      A,(5)+1
        LD      HL,(5)|0
.loop:  DJNZ    .loop
        JR      main.loop
        LD      A,';'           ; a comment, with (parens
        EX      AF,AF'          ; the other set
        DS      3
        DS      2,0AAh
        ALIGN   8,0FFh
        IF      SIZE > 10
        DB      1
        IF      0
        DB      9
        ELSE
        DB      2
        ENDIF
        ELSE
        DB      3
        ENDIF
        INCLUDE "inc/sub.asm"
copy:   LD      HL,code
        LD      DE,0C000h
        LD      BC,codeend-code
        LDIR
        JP      0C000h
code:
        PHASE   0C000h
run:    JP      run
var:    DB      $ & 255
        DEPHASE
codeend:
        ASSERT  codeend - code == 4
        DW      after
after:  LD      (IX-128),5
        BIT     7,(IY+127)
        RST     38h
        IM      2
last:
        END
        this line is not read
