; genquiet.asm: the quiet moves and the lesser promotions, the last stage of a full-width node.
;
; The general generator's list, move for move (gen.asm, G_QUIET), made faster: scores are pushed as in genc.asm, the words go
; out through U (HD6309: W), Y is the piece's history. Every slot has its own copy of the loop's body, as in genc.asm: PATCHG
; writes the piece's history table and routine into it. Pawns before their last rank and castling take the general code.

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
        LDA <BLACKTM
        LBNE QJ16
QSLOT   MACRO                   ; slot less $10
QJ\1    LDB >PL+$10+\1
        BMI .n\@
        STB <GFROM
        LDX #BRD
        ABX
        STX <GPTR
        LDY #.n\@
        STY >GQN+1              ; the way back
        LDY #HIST               ; (operands written by PATCHG)
        JMP >GQN
.n\@
        ENDM
        QSLOT 0
        QSLOT 1
        QSLOT 2
        QSLOT 3
        QSLOT 4
        QSLOT 5
        QSLOT 6
        QSLOT 7
        QSLOT 8
        QSLOT 9
        QSLOT 10
        QSLOT 11
        QSLOT 12
        QSLOT 13
        QSLOT 14
        QSLOT 15
GQEND   EQU *
        IF H6309
        STW <LEND
        ELSE
        STU <LEND
        ENDIF
        STS <SEND
        LDS >SAVES
        RTS
        QSLOT 16
        QSLOT 17
        QSLOT 18
        QSLOT 19
        QSLOT 20
        QSLOT 21
        QSLOT 22
        QSLOT 23
        QSLOT 24
        QSLOT 25
        QSLOT 26
        QSLOT 27
        QSLOT 28
        QSLOT 29
        QSLOT 30
        QSLOT 31
        JMP GQEND
QSIZE   EQU QJ1-QJ0
QOPER   EQU QJ1-2               ; the first copy's jump
QOHIST  EQU QJ1-5               ; and its history

GQN     JMP >GQEND              ; to the next slot's copy
GQQUEEN QLINE 1
        QLINE -1
        QLINE 16
        QLINE -16
GQDIAG  QLINE 17
        QLINE 15
        QLINE -17
        QLINE -15
        JMP GQN
GQROOK  QLINE 1
        QLINE -1
        QLINE 16
        QLINE -16
        JMP GQN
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
GQPW    CMPB #$60
        LBHS GQPRO
        QSTEP 16
        LDX <GPTR
        LDB <GFROM              ; from the first rank two squares
        CMPB #$20
        LBHS GQN
        TST 16,X
        LBNE GQN
        QSTEP 32
        JMP GQN
GQPB    CMPB #$20
        BLO GQPRO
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
        LDX <GPTR
        LDB ,X
        STB <GSLOT
        JSR GPIECE
GQBACK  STS >SAVES
        LDS <SEND
        IF H6309
        STU <LEND
        LDW <LEND
        ENDIF
        JMP GQN
; by kind, White's pawn first and Black's in the place of kind 0
QTAB    FDB GQPB,GQPW,GQKNIG,GQKING,GQN,GQDIAG,GQROOK,GQQUEEN
; the general code's registers and the real stack; U = the words' pointer
GQREAL  PULS X
        IF H6309
        STW <LEND
        LDU <LEND
        ENDIF
        STS <SEND
        LDS >SAVES
        JMP ,X
