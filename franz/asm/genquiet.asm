; genquiet.asm: the quiet moves and the lesser promotions, the last stage of a full-width node.
;
; The general generator's list, move for move (gen.asm, G_QUIET), made faster: scores are pushed as in genc.asm, the words go
; out through U (HD6309: W), Y is the piece's history. Pawns before their last rank and castling take the general code.

; QPUT back: the move GFROM - B on the list with its score, then on at `back`.
QPUT    MACRO
        LDA <GFROM
        IF H6309
        STD ,W++
        ELSE
        STD ,U++
        ENDIF
        CMPD <KIL1
        BEQ .a\@
        CMPD <KIL2
        BEQ .b\@
        LDA B,Y
        PSHS A
        BRA \1
.a\@    LDA #$38
        PSHS A
        BRA \1
.b\@    LDA #$37
        PSHS A
        BRA \1
        ENDM
; QLINE step: the empty squares along a line
QLINE   MACRO
        LDX <GPTR
        LDB <GFROM
.l\@    LEAX \1,X
        LDA ,X
        BNE .n\@
        ADDB #\1
        QPUT .l\@
.n\@
        ENDM
; QSTEP step: one square, if it is empty
QSTEP   MACRO
        LDA \1,X
        BNE .n\@
        LDB <GFROM
        ADDB #\1
        QPUT .n\@
.n\@
        ENDM

GENQUI  LDA #G_QUIET
        STA <GMODE
        STS >SAVES
        LDS <SEND
        IF H6309
        LDW <LEND
        ELSE
        LDU <LEND
        ENDIF
        LDB <KSLOT
        STB <GSLOT
GQ1     LDX #PL
        LDA B,X
        LBMI GQN
        STA <GFROM
        LDX #CODES
        LDA B,X
        TFR A,B
        ANDB #7
        STB <GKIND
        LDB #128
        MUL
        ADDD #HIST
        TFR D,Y
        LDX #BRD
        LDB <GFROM
        ABX
        STX <GPTR
        LDA <GKIND
        CMPA #1
        LBEQ GQPAWN
        CMPA #3
        LBLO GQKNIG
        LBEQ GQKING
        CMPA #5
        LBEQ GQDIAG
        QLINE 1
        QLINE -1
        QLINE 16
        QLINE -16
        LDA <GKIND
        CMPA #7
        LBNE GQN
GQDIAG  QLINE 17
        QLINE 15
        QLINE -17
        QLINE -15
GQN     INC <GSLOT
        LDB <GSLOT
        BITB #15
        LBNE GQ1
        IF H6309
        STW <LEND
        ELSE
        STU <LEND
        ENDIF
        STS <SEND
        LDS >SAVES
        RTS

GQKNIG  QSTEP 33
        QSTEP 31
        QSTEP 18
        QSTEP 14
        QSTEP -14
        QSTEP -18
        QSTEP -31
        QSTEP -33
        JMP GQN
GQKING  QSTEP 1
        QSTEP -1
        QSTEP 16
        QSTEP -16
        QSTEP 17
        QSTEP 15
        QSTEP -17
        QSTEP -15
        LDA <CASTL
        LBEQ GQN
        STY <GHIST
        CLR <GFLAG
        JSR GQREAL
        JSR GCASTLE
        JMP GQBACK
GQPAWN  LDB <GFROM
        ANDB #$70
        LDA <BLACKTM
        BNE GQP2
        CMPB #$60
        LBEQ GQPRO
        QSTEP 16
        LDX <GPTR
        LDB <GFROM              ; from the first rank two squares
        CMPB #$20
        LBHS GQN
        TST 16,X
        LBNE GQN
        QSTEP 32
        JMP GQN
GQP2    CMPB #$10
        BEQ GQPRO
        QSTEP -16
        LDX <GPTR
        LDB <GFROM
        CMPB #$60
        LBLO GQN
        TST -16,X
        LBNE GQN
        QSTEP -32
        JMP GQN
GQPRO   CLR <GFLAG
        BSR GQREAL
        LDB <GSLOT
        JSR GPIECE
GQBACK  STS >SAVES
        LDS <SEND
        IF H6309
        STU <LEND
        LDW <LEND
        ENDIF
        JMP GQN
; the general code's registers and the real stack; U = the words' pointer
GQREAL  PULS X
        IF H6309
        STW <LEND
        LDU <LEND
        ENDIF
        STS <SEND
        LDS >SAVES
        JMP ,X
