; ---- the screen -------------------------------------------------------------------------------
; 0 the title, 1 a line, 2 the voice, 4-8 the words as they are spoken, 9 a line, 10-12 the phonemes
; sent, 14 the line typed, 15 the sources

drawscr: CALL cls
        CALL header
        LXI H,labels
        CALL block
        LXI H,SCREEN+9*64
        MVI B,64
scl9:   MVI M,36h               ; the bottom blocks lit
        INX H
        DCR B
        JNZ scl9
        LXI H,footer
        LXI D,SCREEN+15*64
        CALL puts
        RET

cls:    LXI H,SCREEN
        LXI B,1024
clsl:   MVI M,0A0h
        INX H
        DCX B
        MOV A,B
        ORA C
        JNZ clsl
        RET

header: LXI H,title
        LXI D,SCREEN
        CALL puts
        LXI H,SCREEN+64
        MVI B,64
hdl:    MVI M,1Bh               ; the top blocks lit
        INX H
        DCR B
        JNZ hdl
        RET

; HL text to the screen at DE, to its zero
puts:   MOV A,M
        ORA A
        RZ
        ORI 80h
        STAX D
        INX H
        INX D
        JMP puts

; lines: row, column, text, zero; FFH ends
block:  MOV A,M
        CPI 0FFh
        RZ
        INX H
        PUSH H
        MOV L,A
        MVI H,0
        DAD H
        DAD H
        DAD H
        DAD H
        DAD H
        DAD H
        XCHG
        POP H
        MOV A,M
        INX H
        PUSH H
        LXI H,SCREEN
        DAD D
        MOV E,A
        MVI D,0
        DAD D
        XCHG
        POP H
        CALL puts
        INX H
        JMP block

; row A cleared (spaces) from column 0
clrrow: MOV L,A
        MVI H,0
        DAD H
        DAD H
        DAD H
        DAD H
        DAD H
        DAD H
        LXI D,SCREEN
        DAD D
        MVI B,64
crl:    MVI M,0A0h
        INX H
        DCR B
        JNZ crl
        RET

; the voice line (row 2)
modeln: MVI A,2
        CALL clrrow
        LDA mode
        ORA A
        LXI H,m1976
        JZ mdl
        LXI H,m2026
mdl:    LXI D,SCREEN+2*64
        JMP puts

; the words' and phonemes' rows cleared, their cursors at the start
areas:  MVI C,WROW
arw:    MOV A,C
        PUSH B
        CALL clrrow
        POP B
        INR C
        MOV A,C
        CPI PROW+PROWS
        JC arw
        MVI A,9                 ; row 9 is the line between them
        LXI H,SCREEN+9*64
        MVI B,64
arl:    MVI M,36h
        INX H
        DCR B
        JNZ arl
        LXI H,SCREEN+WROW*64
        SHLD wpos
        LXI H,SCREEN+PROW*64
        SHLD ppos
        LXI H,cues
        SHLD pcq
        RET

; the line typed, row 14
inclr:  MVI A,IROW
        CALL clrrow
        LXI H,SCREEN+IROW*64
        MVI M,'>'+80h
        RET
inshow: MVI A,IROW
        CALL clrrow
        LXI H,SCREEN+IROW*64
        MVI M,'>'+80h
        LXI H,line
        LXI D,SCREEN+IROW*64+2
        CALL puts
        MVI A,'_'+80h           ; the cursor
        STAX D
        RET

; the word showw (0-63) as it is spoken: its text from norm to the next word's start (a space
; before punctuation left out); a new row when it does not fit
wshow:  LDA showw
        MOV C,A
        ADD A
        MOV E,A
        MVI D,0
        LXI H,toks
        DAD D
        MOV E,M
        INX H
        MOV D,M                 ; DE: the word in norm
        LDA ntok                ; the end: the next word's start, else norm's end
        DCR A
        CMP C
        JZ wsend
        INX H
        MOV A,M
        INX H
        MOV H,M
        MOV L,A
        JMP wsgo
wsend:  LXI H,0FFFFh
wsgo:   SHLD wend
        ; the length to see whether it fits the row
        PUSH D
        MVI B,0
wsln:   CALL wsat
        JZ wsfit
        INR B
        INX D
        JMP wsln
wsfit:  POP D
        LHLD wpos               ; column + length > 63: the next row
        MOV A,L
        ANI 3Fh
        ADD B
        CPI 64
        JC wsput
        CALL wnl
wsput:  CALL wsat
        JZ wsx
        LDAX D
        CPI ' '
        JNZ wsp2
        PUSH D                  ; a space before punctuation is left out
        INX D
        LDAX D
        POP D
        CALL alnum
        JNC wsskip
        MVI A,' '
wsp2:   ORI 80h
        LHLD wpos
        MOV M,A
        INX H
        SHLD wpos
        MOV A,L
        ANI 3Fh
        CZ wnl0
wsskip: INX D
        JMP wsput
wsx:    RET
; Z when DE is at the word's end (wend) or norm's end
wsat:   LDAX D
        ORA A
        RZ
        LHLD wend
        MOV A,E
        CMP L
        RNZ
        MOV A,D
        CMP H
        RET
; to the next words' row; at the last row the rows move up
wnl:    LHLD wpos
        MOV A,L
        ANI 0C0h
        MOV L,A
        LXI B,64
        DAD B
        SHLD wpos
wnl0:   LHLD wpos
        LXI B,0-(SCREEN+(WROW+WROWS)*64)
        DAD B
        RNC
        PUSH D
        LXI H,SCREEN+(WROW+1)*64 ; scroll the words' rows up one
        LXI D,SCREEN+WROW*64
        LXI B,(WROWS-1)*64
wsc:    MOV A,M
        STAX D
        INX H
        INX D
        DCX B
        MOV A,B
        ORA C
        JNZ wsc
        XCHG
        MVI B,64
wsc2:   MVI M,0A0h
        INX H
        DCR B
        JNZ wsc2
        LXI H,SCREEN+(WROW+WROWS-1)*64
        SHLD wpos
        POP D
        RET

; the next phoneme cue's name on the phonemes' rows
pshow:  LHLD pcq
psf:    MOV A,M
        INX H
        MOV B,M
        INX H
        CPI ENDB
        RZ
        ORA A
        JNZ psf
        SHLD pcq
        MOV A,B
        ANI 3Fh
        MOV E,A                 ; the name: 4 characters a phoneme in scnames
        MVI D,0
        LXI H,scnames
        DAD D
        DAD D
        DAD D
        DAD D
        XCHG
        LHLD ppos               ; room for 5 on the row?
        MOV A,L
        ANI 3Fh
        CPI 59
        JC psput
        MOV A,L
        ANI 0C0h
        MOV L,A
        LXI B,64
        DAD B
        PUSH H
        LXI B,0-(SCREEN+(PROW+PROWS)*64)
        DAD B
        POP H
        JNC psput2
        PUSH D
        CALL pscroll
        POP D
        LXI H,SCREEN+(PROW+PROWS-1)*64
psput2: SHLD ppos
psput:  LHLD ppos
        MVI B,4
psc:    LDAX D
        CPI ' '
        JZ psc2
        ORI 80h
        MOV M,A
        INX H
psc2:   INX D
        DCR B
        JNZ psc
        MVI M,0A0h
        INX H
        SHLD ppos
        RET
pscroll:
        LXI H,SCREEN+(PROW+1)*64
        LXI D,SCREEN+PROW*64
        LXI B,(PROWS-1)*64
psl:    MOV A,M
        STAX D
        INX H
        INX D
        DCX B
        MOV A,B
        ORA C
        JNZ psl
        XCHG
        MVI B,64
psl2:   MVI M,0A0h
        INX H
        DCR B
        JNZ psl2
        RET

wpos:   DW 0
ppos:   DW 0
pcq:    DW 0
wend:   DW 0
