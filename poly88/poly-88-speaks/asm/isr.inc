; Poly Speaks' and Altair Speaks' shared interrupt handler (moved here unchanged from speaks.a80 on 25 Nov
; 2026): entered with PSW, B, D and H pushed (Poly: RST 1 in the Monitor and the PROMs; Altair: its RST 7
; stub), it gives the SC-01 the next phoneme cue and ends with the registers popped, EI and RET.

; the interrupt: the next cue(s), one phoneme to the chip at most
isr:    LHLD qp
isrl:   MOV A,M
        INX H
        CPI ENDB
        JZ isrend
        MOV B,M
        INX H
        ORA A
        JZ isrph
        CPI 1
        JZ isrclk
        MOV A,B                 ; a word starts
        STA curw
        JMP isrl
isrclk: MOV A,B
        ORI PARAM
        OUT PPORT
        JMP isrl
isrph:  MOV A,B
        OUT SPORT
        SHLD qp
        LDA sent
        INR A
        STA sent
        JMP isrx
isrend: DCX H
        SHLD qp
        XRA A
        OUT PPORT               ; the interrupt off
        INR A
        STA done
isrx:   POP H
        POP D
        POP B
        POP PSW
        EI
        RET

