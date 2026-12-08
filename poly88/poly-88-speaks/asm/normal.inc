; Poly Speaks' and Altair Speaks' shared stage 1 (moved here unchanged from speaks.a80 on 25 Nov 2026, so that
; Altair Speaks assembles the same code): the typed line to the normalized text, numbers in words in 2026.
; It uses the program's variables (mode, ntype, np, lp, nval, nst) and the buffers line and norm.

; ---- 1. normalize -----------------------------------------------------------------------------
; line -> norm: capitals, a space around every group of non-letters, one space between tokens, a
; space at each end; in 2026 a number of up to five digits (to 65535) in words
normal: LXI H,norm-1
        MVI M,0
        INX H
        MVI M,' '
        INX H
        SHLD np
        LXI H,line
        SHLD lp
        MVI A,0
        STA ntype               ; 0 after a space, 1 a letter, 2 another character
nloop:  LHLD lp
        MOV A,M
        ORA A
        JZ nend
        INX H
        SHLD lp
        CPI 'a'
        JC nup
        CPI 'z'+1
        JNC nup
        SUI 20h
nup:    MOV B,A                 ; 2026: ! ends a sentence, ; and : are commas
        LDA mode
        ORA A
        MOV A,B
        JZ nup2
        CPI '!'
        JNZ nup1
        MVI A,'.'
nup1:   CPI ';'
        JZ nup3
        CPI ':'
        JNZ nup2
nup3:   MVI A,','
nup2:   CPI ' '+1
        JC nspace
        CPI 'A'
        JC nother
        CPI 'Z'+1
        JC nletter
nother: MOV B,A
        LDA mode
        ORA A
        JZ noth2
        MOV A,B
        CPI '0'
        JC noth2
        CPI '9'+1
        JNC noth2
        CALL number             ; in 2026: a number in words, or the digits as they stand
        JMP nloop
noth2:  LDA ntype
        CPI 1
        CZ nsp
        MVI A,2
        STA ntype
        MOV A,B
        CALL nput
        JMP nloop
nletter:
        MOV B,A
        LDA ntype
        CPI 2
        CZ nsp
        MVI A,1
        STA ntype
        MOV A,B
        CALL nput
        JMP nloop
nspace: CALL nsp0
        JMP nloop
nend:   CALL nsp0
        XRA A
        CALL nput
        RET
; a space unless the last character is one
nsp0:   LDA ntype
        ORA A
        RZ
nsp:    MVI A,' '
        CALL nput
        XRA A
        STA ntype
        RET
nput:   LHLD np
        MOV M,A
        INX H
        SHLD np
        RET

; at lp-1 a digit: a run of up to five digits to 65535 becomes words; a longer or larger run is
; copied as it stands (the 1976 rules read it digit by digit). Returns with the run used.
number: LHLD lp
        DCX H
        SHLD nst
        LXI D,0                 ; the value
        MVI C,0                 ; digits
numl:   MOV A,M
        CPI '0'
        JC numd
        CPI '9'+1
        JNC numd
        INR C
        MOV A,C
        CPI 6
        JNC numno
        PUSH H
        MOV H,D                 ; DE = DE x 10 + digit
        MOV L,E
        DAD H
        JC numnop
        DAD H
        JC numnop
        DAD D
        JC numnop
        DAD H
        JC numnop
        XCHG
        POP H
        MOV A,M
        SUI '0'
        ADD E
        MOV E,A
        MOV A,D
        ACI 0
        MOV D,A
        JC numno
        INX H
        JMP numl
numnop: POP H
numno:  LDA ntype               ; not a number to say: the digits as they stand
        CPI 1
        CZ nsp
        MVI A,2
        STA ntype
        LHLD nst
numc:   MOV A,M
        CPI '0'
        JC numce
        CPI '9'+1
        JNC numce
        PUSH H
        CALL nput
        POP H
        INX H
        JMP numc
numce:  SHLD lp
        RET
numd:   SHLD lp                 ; the number's end
        XCHG
        SHLD nval
        CALL nsp0
        LHLD nval
        LXI D,1000
        CALL div16              ; HL = thousands, DE = the rest
        PUSH D
        MOV A,H
        ORA L
        JZ numh
        CALL say1000
        LXI H,wthou
        CALL nword
        POP H
        PUSH H
        MOV A,H
        ORA L
        JZ numx
numh:   POP H
        PUSH H
        CALL say1000z
numx:   POP H
        RET
; HL < 1000 in words; 0 says ZERO only when it is the whole number
say1000z:
        MOV A,H
        ORA L
        JNZ say1000
        LHLD nval
        MOV A,H
        ORA L
        RNZ
say1000:
        LXI D,100
        CALL div16              ; HL = hundreds, DE = the rest
        PUSH D
        MOV A,L
        ORA A
        JZ s10
        CALL sayone
        LXI H,whund
        CALL nword
        POP D
        PUSH D
        MOV A,E
        ORA A
        JZ s10x
s10:    POP D
        PUSH D
        MOV A,E
        CPI 20
        JC s10o
        MVI B,0                 ; the tens
s10t:   SUI 10
        INR B
        CPI 10
        JNC s10t
        MOV C,A
        MOV A,B
        PUSH B
        CALL saytens
        POP B
        MOV A,C
        ORA A
        JZ s10x
s10o:   CALL sayone
s10x:   POP D
        RET
; the A-th word of the ones (0-19) or of the tens (0-9), and a space
sayone: LXI H,wones
        JMP saynth
saytens:
        LXI H,wtens
saynth: MOV C,A
skw:    MOV A,C
        ORA A
        JZ nword
skw1:   MOV A,M
        INX H
        ORA A
        JNZ skw1
        DCR C
        JMP skw
; the word at HL (zero at its end) and a space after it
nword:  MOV A,M
        ORA A
        JZ nwend
        PUSH H
        CALL nput
        POP H
        INX H
        JMP nword
nwend:  MVI A,1
        STA ntype
        JMP nsp
; HL / DE: HL the quotient, DE the remainder
div16:  MOV B,H
        MOV C,L
        LXI H,0
dvl:    MOV A,C
        SUB E
        MOV C,A
        MOV A,B
        SBB D
        MOV B,A
        JC dvx
        INX H
        JMP dvl
dvx:    MOV A,C
        ADD E
        MOV E,A
        MOV A,B
        ADC D
        MOV D,A
        RET

