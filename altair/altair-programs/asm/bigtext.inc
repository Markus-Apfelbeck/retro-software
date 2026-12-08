; bigtext.inc: big letters on the Teletype, each made of its own character, from the 5 x 7 FONT.
; New software of 2026 by the calculator and computer museum project; MIT licence.
; BIG: HL = the text (zero-terminated, 20h-5Fh), B = the width of a dot in columns (1 or 2), C = the
; left margin. Seven lines; a letter is 5 dots and a gap of one; a line ends after its last dot.
; Needs outc, crlf (tty.inc) and FONT (font.inc).

bigs    EQU 3D10h               ; the text
bigsc   EQU 3D12h               ; the dot's width
bigm    EQU 3D13h               ; the margin
bigr    EQU 3D14h               ; the row's bit
bigc    EQU 3D15h               ; the letter
bigp    EQU 3D16h               ; spaces owed (sent only before a dot)

big:    SHLD bigs
        MOV A,B
        STA bigsc
        MOV A,C
        STA bigm
        MVI A,1
        STA bigr
bigrow: LDA bigm
        STA bigp
        LHLD bigs
bigch:  MOV A,M
        ORA A
        JZ bigeol
        PUSH H
        STA bigc
        SUI 20h
        MOV L,A
        MVI H,0
        MOV E,L
        MOV D,H
        DAD H
        DAD H
        DAD D                   ; 5 * (letter - 20h)
        LXI D,FONT
        DAD D
        MVI C,5
bigcol: LDA bigr
        ANA M
        JZ bigsp
        CALL owed               ; the spaces before this dot
        LDA bigsc
        MOV B,A
bigdot: LDA bigc
        CALL outc
        DCR B
        JNZ bigdot
        JMP bignx
bigsp:  CALL bigadd
bignx:  INX H
        DCR C
        JNZ bigcol
        CALL bigadd             ; the gap between letters
        POP H
        INX H
        JMP bigch
bigeol: CALL crlf
        LDA bigr
        ADD A
        STA bigr
        CPI 80h
        JNZ bigrow
        RET

; BIGADD: owes one dot's width of spaces.
bigadd: LDA bigsc
        MOV B,A
        LDA bigp
        ADD B
        STA bigp
        RET

; OWED: sends the spaces owed.
owed:   LDA bigp
        ORA A
        RZ
        DCR A
        STA bigp
        MVI A,' '
        CALL outc
        JMP owed
