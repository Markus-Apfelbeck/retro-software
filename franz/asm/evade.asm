; evade.asm: the answers to a check. (c/movegen.c, generate_evasions: the same moves in the same order)
;
; The king's steps; then, if one piece alone gives the check, for each square where it can be ended (its own, then those
; between it and the king, from the king on) the pieces that reach the square, by slot, and last the pawns that step there or
; take en passant. A pinned piece and a king's step into an attack are found when the move is made.

EVTO    EQU SQT         ; the square to reach
EVCHK   EQU SBEST       ; the checking piece's square
EVKING  EQU SFROM       ; the king's
EVN     EQU SDEPTH      ; how many pieces give check
EVUP    EQU SSIDE       ; a pawn's step
EVDIR   EQU SNEXT       ; the step from the king to the checking piece, 0 if it stands next to him or is a knight

; EVLOOK slot,routine: calls the routine if the piece in the slot attacks EVTO over an empty board. B = its square, A = how.
EVLOOK  MACRO
        LDB >PL+\1
        LDA B,Y
        BEQ .n\@
        ANDA >KMASK+\1
        BEQ .n\@
        JSR \2
.n\@
        ENDM
EVSLOTS  MACRO                   ; first slot, routine; the king is left out
        EVLOOK \1+1,\2
        EVLOOK \1+2,\2
        EVLOOK \1+3,\2
        EVLOOK \1+4,\2
        EVLOOK \1+5,\2
        EVLOOK \1+6,\2
        EVLOOK \1+7,\2
        EVLOOK \1+8,\2
        EVLOOK \1+9,\2
        EVLOOK \1+10,\2
        EVLOOK \1+11,\2
        EVLOOK \1+12,\2
        EVLOOK \1+13,\2
        EVLOOK \1+14,\2
        EVLOOK \1+15,\2
        ENDM

GENEVA  CLRA
        STA <GMODE              ; G_ALL
        STA <GFLAG
        STA <EVN
        STA <EVDIR
        LDX #PL
        LDB <KSLOT
        STB <GSLOT
        LDB B,X
        STB <EVKING
        JSR EVAIM
        LDA <BLACKTM
        LBNE EVB
        LDA #$10
        STA <EVUP
        EVSLOTS $20,EVFOUND
        JMP EVK
EVB     LDA #-$10
        STA <EVUP
        EVSLOTS $10,EVFOUND
EVK     LDU <LEND
        JSR GPSET
        LDY #KSTEP
        JSR GLEAP
        LDA <EVN
        DECA
        BNE EVQUIT               ; two pieces: only the king can help
        LDB <EVCHK
        BSR EVON
        LDA <EVDIR
        BEQ EVQUIT
        LDB <EVKING
EVK1    ADDB <EVDIR
        CMPB <EVCHK
        BEQ EVQUIT
        PSHS B
        BSR EVON
        PULS B
        BRA EVK1
EVQUIT   STU <LEND
        RTS

; EVAIM: the square to reach is B; Y + square = who attacks it from there.
EVAIM   STB <EVTO
        LDY #RATK
        NEGB
        LEAY B,Y
        RTS

; EVOPEN: Z set: the way from EVTO to the piece on B is open, A = the step.
EVOPEN  STB <TMP
        SUBB <EVTO
        LDX #DIRT
        LDA B,X
        LDX #BRD
        LDB <EVTO
        ABX
EVO1    LEAX A,X
        LDB ,X
        BEQ EVO1
        LDX #PL
        LDB B,X
        CMPB <TMP
        RTS

EVFOUND BITA #A_FAR
        BEQ EVF1
        BSR EVOPEN
        BNE EVF9
        STA <EVDIR
        LDB <TMP
EVF1    STB <EVCHK
        INC <EVN
EVF9    RTS

; EVON: every way to get to the square B but the king's.
EVON    BSR EVAIM
        LDA <BLACKTM
        LBNE EVONB
        EVSLOTS $10,EVHIT
        JMP EVPAWN
EVONB   EVSLOTS $20,EVHIT
EVPAWN  LDB <EVTO
        CMPB <EVCHK
        BNE EVSTEP
        ADDB <EVUP              ; en passant: the checking pawn has just made its double step
        CMPB <EPSQ
        LBNE EVF9
        LDB <EVCHK
        DECB
        BSR EVEP
        LDB <EVCHK
        INCB
EVEP    BSR EVOWN
        LBNE EVF9
        LDA #$80
        STA <GFLAG
        LDA <EPSQ
        JMP PUT
EVSTEP  SUBB <EVUP              ; a pawn steps in between
        BSR EVOWN
        BEQ EVP1
        LDB ,X
        LBNE EVF9
        LDA <EVTO               ; or makes its double step
        ANDA #$70
        LDB <EVTO
        SUBB <EVUP
        SUBB <EVUP
        TST <BLACKTM
        BNE EVS1
        CMPA #$30
        LBNE EVF9
        BRA EVS2
EVS1    CMPA #$40
        LBNE EVF9
EVS2    BSR EVOWN
        LBNE EVF9
EVP1    LDA <EVTO
        BITA #$70               ; its last rank is the first or the eighth
        LBEQ GPPRO
        TFR A,B
        ANDB #$70
        CMPB #$70
        LBEQ GPPRO
        JMP PUT

; EVOWN: Z set: a pawn of the side to move stands on B; it is the piece in hand. X = BRD + B.
EVOWN   LDX #BRD
        ABX
        LDA ,X
        BLE EVO8
        BITA <EMASK
        BNE EVO9
        PSHS B,X
        STA <GSLOT
        LDX #KMASK
        LDA A,X
        BITA #A_WP+A_BP
        BEQ EVO7
        BSR GPSET
        PULS B,X
        CLRA                    ; (Z set)
        RTS
EVO7    PULS B,X
EVO8    LDA #1
EVO9    RTS

; EVHIT: a piece on B that attacks EVTO over an empty board: its move, if the way is open. Keeps Y.
EVHIT   BITA #A_WP+A_BP
        BNE EVH2
        BITA #A_FAR
        BEQ EVH1
        JSR EVOPEN
        BNE EVO9
        LDB <TMP
EVH1    BSR EVSET
        LDA <EVTO
        JMP PUT
EVH2    LDA <EVTO               ; a pawn: only to take
        CMPA <EVCHK
        BNE EVO9
        BSR EVSET
        BRA EVP1
EVSET   LDX #BRD
        ABX
        LDB ,X
        STB <GSLOT
; GPSET: the piece in GSLOT is the one in hand: GFROM, GKIND, GHIST, GPTR. Clobbers A, B, X.
GPSET   LDB <GSLOT
        LDX #PL
        LDA B,X
        STA <GFROM
        LDX #CODES
        LDA B,X
        TFR A,B
        ANDB #7
        STB <GKIND
        LDB #128
        MUL
        ADDD #HIST
        STD <GHIST
        LDX #BRD
        LDB <GFROM
        ABX
        STX <GPTR
        RTS
