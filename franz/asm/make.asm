; make.asm: a move on the board and back.
;
; Make writes the child's state into the child's page (Y) and leaves the parent's page as it is, so unmake has only the
; board and the lists to put back. The move is a word, from and to. Bit 7 of the first byte marks the moves that need more
; than this: promotions, castling, en passant (SPECIAL, below).

; MKBOARD: the move D, no special one, on the board and in the list; MSLOT, MCAP. X = PL; the slots in E, F (HD6309), the mover's in A (MC6809).
MKBOARD MACRO
        IF H6309
        LDX #BRD
        LDE A,X                 ; the mover's slot
        LDF B,X                 ; the victim's
        CLR A,X
        STE B,X
        STW <MSLOT
        LDX #PL
        STB E,X
        ELSE
        LDX #BRD
        LDA A,X
        STA <MSLOT
        LDA B,X
        STA <MCAP
        LDA <MFROM
        CLR A,X
        LDA <MSLOT
        STA B,X
        LDX #PL
        STB A,X
        ENDIF
        ENDM
; MKRECS: X, U = the mover's records on from and to.
MKRECS  MACRO
        LDX #PPAGE
        IF H6309
        LDA E,X
        CLRB
        TFR D,X
        TFR D,U
        LDB <MFROM
        ABX
        ABX
        ABX
        ABX
        LDB <MTO
        CLRA
        LSLD
        LSLD
        ADDR D,U
        ELSE
        LDA A,X
        STA <TMP
        LDB <MTO
        LDA #4
        MUL
        ADDA <TMP
        TFR D,U
        LDB <MFROM
        LDA #4
        MUL
        ADDA <TMP
        TFR D,X
        ENDIF
        ENDM
; MKSCORE done: the child's state without its key, for a capture; on at `done`, or falls through (see MKNOKEY). In: X, U as MKRECS leaves
; them, E, F or TMP; it loads Y = the child's page itself.
MKSCORE MACRO
        LDY #PPAGE              ; the victim's record lies as far into its pages as the mover's on the same square
        IF H6309
        LDA F,Y
        SUBA E,Y
        ELSE
        LDB <MCAP
        LDA B,Y
        SUBA <TMP
        ENDIF
        CLRB
        LEAY D,U
        LDD <MG
        SUBD RMG,X
        ADDD RMG,U
        SUBD RMG,Y
        IF H6309
        TFR D,W
        ELSE
        STD <TMP
        ENDIF
        LDD <EG
        SUBD REG,X
        ADDD REG,U
        SUBD REG,Y
        LDY <CHILD
        STD EG,Y
        IF H6309
        STW MG,Y
        ELSE
        LDD <TMP
        STD MG,Y
        ENDIF
        LDB <MCAP
        LDX #PL
        LDA #$80
        STA B,X
        LDX #PHS
        LDA <PHASE
        SUBA B,X
        TFR A,B
        LDA #$80
        STD EPSQ,Y
        CLRA                    ; the clock starts at 0
        LDB <CASTL
        STD HMC,Y
        BEQ \1
        LDX #CRM
        LDA <MFROM
        ANDB A,X
        LDA <MTO
        ANDB A,X
        STB CASTL,Y
        ENDM

; MAKE: the move D from the node in DP. Out: MOVE, MSLOT, MCAP; the child's state. Clobbers all.
        IF H6309
MAKE    STD <MOVE
        LBMI MKSPEC
        MKBOARD
MKSTATE MKRECS                  ; (E, F = the slots)
        LDY <CHILD
        TSTF
        BNE MK1
        CMPX #OFFREC
        BLO MK2
        LDA <HMC
        INCA
MKKEY   LDB <CASTL              ; A = the new clock
        STD HMC,Y
        IF QUIETT==0
        LDB <DEPTH              ; the child is a quiescence node with a young clock: no key (MKNOKEY says why)
        CMPB #1
        BHI MKKEY1
        CMPA #3
        BLO MKNK2
        ENDIF
MKKEY1  LDD ,X
        EORD ,U
        EORD <KEY
        EORD #ZSIDE0
        STD KEY,Y
        LDD 2,X
        EORD 2,U
        EORD <KEY+2
        EORD #ZSIDE2
        STD KEY+2,Y
MKNK2   LDD <MG
        SUBD RMG,X
        ADDD RMG,U
        STD MG,Y
        LDD <EG
        SUBD REG,X
        ADDD REG,U
        STD EG,Y
        LDA #$80
        LDB <PHASE
        STD EPSQ,Y
        LDA <EPSQ
        LBPL MKEP                ; an e.p. square goes: its key out
MK3     LDB <CASTL
        BNE MKCR                ; rights may go
MK4     LDB <MCAP
        BNE MKCAP
        RTS
; a capture: the clock starts again
MK1     EQU *
        IF QUIETT==0
        LDB <DEPTH
        CMPB #1
        LBLS MKNOKEY
        ENDIF
        CLRA
        BRA MKKEY
; a pawn or a king
MK2     CMPX #KINGREC
        BHS MKKING
        LDA <MFROM
        EORA <MTO
        CMPA #$20
        LBEQ MKDBL
        CLRA
        BRA MKKEY
MKKING  LDA <HMC
        INCA
        BRA MKKEY

; the victim's slot, phase, key and scores out
MKCAP   LDA <MTO
MKCAPAT TFR D,W                 ; A = its square, B = its slot
        LDX #PL
        LDA #$80
        STA F,X
        LDX #PHS
        LDA <PHASE
        SUBA F,X
        STA PHASE,Y
        LDX #PPAGE
        LDA F,X
        CLRB
        TFR D,X
        TFR E,B
        ABX
        ABX
        ABX
        ABX
        LDD KEY,Y
        EORD ,X
        STD KEY,Y
        LDD KEY+2,Y
        EORD 2,X
        STD KEY+2,Y
        LDD MG,Y
        SUBD RMG,X
        STD MG,Y
        LDD EG,Y
        SUBD REG,X
        STD EG,Y
        RTS

; castling rights: what the two squares keep of them
MKCR    LDX #CRM
        LDW <MOVE
        ANDB E,X
        ANDB F,X
        CMPB <CASTL
        BEQ MK4
        STB CASTL,Y
        LDX #CKEY
        LSLB
        LSLB
        LEAU B,X
        LDB <CASTL
        LSLB
        LSLB
        ABX
        LDD KEY,Y
        EORD ,X
        EORD ,U
        STD KEY,Y
        LDD KEY+2,Y
        EORD 2,X
        EORD 2,U
        STD KEY+2,Y
        JMP MK4

MKEP    JSR EPKEY
        LDD KEY,Y
        EORD ,X
        STD KEY,Y
        LDD KEY+2,Y
        EORD 2,X
        STD KEY+2,Y
        JMP MK3

        ELSE

MAKE    STD <MOVE
        LBMI MKSPEC
        MKBOARD
MKSTATE MKRECS                  ; (A = the slot)
        LDY <CHILD
        LDA <MCAP
        BNE MK1
        CMPX #OFFREC
        BLO MK2
        LDA <HMC
        INCA
MKKEY   LDB <CASTL
        STD HMC,Y
        IF QUIETT==0
        LDB <DEPTH
        CMPB #1
        BHI MKKEY1
        CMPA #3
        BLO MKNK2
        ENDIF
MKKEY1  LDD ,X
        EORA ,U
        EORB 1,U
        EORA <KEY
        EORB <KEY+1
        EORA #ZSIDE0>>8
        EORB #ZSIDE0&255
        STD KEY,Y
        LDD 2,X
        EORA 2,U
        EORB 3,U
        EORA <KEY+2
        EORB <KEY+3
        EORA #ZSIDE2>>8
        EORB #ZSIDE2&255
        STD KEY+2,Y
MKNK2   LDD <MG
        SUBD RMG,X
        ADDD RMG,U
        STD MG,Y
        LDD <EG
        SUBD REG,X
        ADDD REG,U
        STD EG,Y
        LDA #$80
        LDB <PHASE
        STD EPSQ,Y
        LDA <EPSQ
        LBPL MKEP
MK3     LDB <CASTL
        BNE MKCR
MK4     LDB <MCAP
        BNE MKCAP
        RTS
MK1     EQU *
        IF QUIETT==0
        LDB <DEPTH
        CMPB #1
        LBLS MKNOKEY
        ENDIF
        CLRA
        BRA MKKEY
MK2     CMPX #KINGREC
        BHS MKKING
        LDA <MFROM
        EORA <MTO
        CMPA #$20
        LBEQ MKDBL
        CLRA
        BRA MKKEY
MKKING  LDA <HMC
        INCA
        BRA MKKEY

MKCAP   LDA <MTO
MKCAPAT STD <TMP                ; A = the victim's square, B = its slot
        LDX #PL
        LDA #$80
        STA B,X
        LDX #PHS
        LDA <PHASE
        SUBA B,X
        STA PHASE,Y
        LDX #PPAGE
        LDA B,X
        CLRB
        TFR D,X
        LDB <TMP
        ABX
        ABX
        ABX
        ABX
        JSR MKXKEY
        LDD MG,Y
        SUBD RMG,X
        STD MG,Y
        LDD EG,Y
        SUBD REG,X
        STD EG,Y
        RTS

MKCR    LDX #CRM
        LDA <MFROM
        ANDB A,X
        LDA <MTO
        ANDB A,X
        CMPB <CASTL
        BEQ MK4
        STB CASTL,Y
        LDX #CKEY
        LSLB
        LSLB
        ABX
        BSR MKXKEY
        LDX #CKEY
        LDB <CASTL
        LSLB
        LSLB
        ABX
        BSR MKXKEY
        BRA MK4

MKEP    JSR EPKEY
        BSR MKXKEY
        JMP MK3
        ENDIF

; A capture at depth 1 or 0: the child and all below it are quiescence nodes. They probe no table and make no null move, and the
; clock starts at 0 and cannot reach 4, from where repetitions are looked up: nobody reads their keys, so none is made. The same
; holds after a quiet move at depth 1 that leaves the clock at 2 or less: only one more quiet move, the reply to a check, can follow.
; (The proof is LEO's, leo/engine/engine.a, SRMV.) X, U = the mover's records; E, F = the two slots (HD6309), TMP = the mover's page (MC6809).
MKNOKEY MKSCORE MKNK1
MKNK1   RTS

; MKXKEY: the child's key ^= the key at X. Clobbers D.
MKXKEY  LDD KEY,Y
        EORA ,X
        EORB 1,X
        STD KEY,Y
        LDD KEY+2,Y
        EORA 2,X
        EORB 3,X
        STD KEY+2,Y
        RTS

; A pawn's double step: the state as for any quiet pawn move, then the square behind it, if an enemy pawn stands beside.
MKDBL   CLRA
        BSR MKGO
        LDX #BRD
        LDB <MTO
        ABX
        LDY #KMASK
        LDB 1,X
        BSR MKPAWN
        BNE MKD1
        LDB -1,X
        BSR MKPAWN
        BNE MKD1
        RTS
MKD1    LDY <CHILD
        LDA <MFROM
        ADDA <MTO
        LSRA
        STA EPSQ,Y
        JSR EPKEY
        BRA MKXKEY
; Z clear if the slot B is an enemy pawn. (An off-board cell, $80, is no slot; its table entry must not be read.)
MKPAWN  BITB <EMASK
        BEQ MKP9
        LDB B,Y
        BITB #A_WP+A_BP
MKP9    RTS
MKGO    JMP MKKEY

; ==== the special moves ===============================================================================================
; From bit 7 set; the kind k in from bit 3 (4), to bit 7 (2), to bit 3 (1): 0 e.p., 4 castling, else the kind promoted to.

; SPKIND: B = k of the move at MOVE; MFROM and MTO become plain squares. Clobbers A.
SPKIND  LDD <MOVE
        PSHS B
        LSRA
        LSRA
        LSRA                    ; from bit 3 in bit 0
        ANDA #1
        LSLB                    ; to bit 7
        ROLA
        PULS B
        LSRB
        LSRB
        LSRB
        LSRB                    ; to bit 3
        ROLA
        PSHS A
        LDD <MOVE
        ANDA #$77
        ANDB #$77
        STD <MOVE
        PULS B,PC

MKSPEC  LDD <MOVE
        STD <GSAVE              ; the coded word goes back into MOVE at the end
        BSR SPKIND
        PSHS B
        LDX #BRD
        LDA <MFROM
        LDB A,X
        STB <MSLOT
        CLR A,X
        LDA <MTO
        LDB A,X
        STB <MCAP
        LDB <MSLOT
        STB A,X
        LDX #PL
        STA B,X
        LDB ,S
        BEQ MSEP
        CMPB #4
        BEQ MSCAS
; a promotion: the pawn's record out, the new piece's in
        LDY <CHILD
        LDX #PAWNREC
        LDA <EMASK
        CMPA #$20
        BEQ MSP1
        LEAX $200,X
MSP1    LDB <MFROM
        ABX
        ABX
        ABX
        ABX
        PSHS X
        LDX #CODES              ; the new code: the kind and the pawn's colour bit
        LDB <MSLOT
        LDA B,X
        ANDA #8
        ORA 2,S
        JSR SETSLOT
        LDX #PPAGE
        LDA B,X
        CLRB
        TFR D,X
        LDB <MTO
        ABX
        ABX
        ABX
        ABX
        TFR X,U
        PULS X
        CLRA
        JSR MKKEY
        LDX #PHS
        LDB <MSLOT
        LDA B,X
        ADDA PHASE,Y
        STA PHASE,Y
        BRA MSEND
; en passant: a quiet pawn move, then the pawn beside the from-square out
MSEP    BSR MSQUIET
        LDA <MFROM
        ANDA #$70
        STA <TMP
        LDA <MTO
        ANDA #$07
        ORA <TMP
        LDX #BRD
        LDB A,X
        CLR A,X
        STB <MCAP
        JSR MKCAPAT
        BRA MSEND
; castling: the king as in any move, then the rook
MSCAS   BSR MSQUIET
        BSR ROOKSQ              ; A = the corner, B = the square beside the king
        BSR MOVROOK
        LDX #PPAGE
        LDB <TMP+2
        LDA B,X
        CLRB
        TFR D,X
        LDB <TMP
        ABX
        ABX
        ABX
        ABX
        BSR MSOUT
        LDX #PPAGE
        LDB <TMP+2
        LDA B,X
        CLRB
        TFR D,X
        LDB <TMP+1
        ABX
        ABX
        ABX
        ABX
        JSR MKXKEY
        LDD MG,Y
        ADDD RMG,X
        STD MG,Y
        LDD EG,Y
        ADDD REG,X
        STD EG,Y
MSEND   LDD <GSAVE
        STD <MOVE
        PULS B,PC
MSOUT   JSR MKXKEY
        LDD MG,Y
        SUBD RMG,X
        STD MG,Y
        LDD EG,Y
        SUBD REG,X
        STD EG,Y
        RTS
; the state after a move that takes nothing; MCAP is 0
MSQUIET CLR <MCAP
        IF H6309
        LDW <MSLOT
        ELSE
        LDA <MSLOT
        ENDIF
        JMP MKSTATE

; ROOKSQ: for the king's target MTO: A = the rook's corner, B = its square beside the king.
ROOKSQ  LDA <MTO
        TFR A,B
        BITA #4                 ; g1, g8 (file 6) or c1, c8 (file 2)
        BEQ RS1
        INCA
        DECB
        RTS
RS1     SUBA #2
        INCB
        RTS
; MOVROOK: the rook from A to B; TMP = from, to, slot. Clobbers A, B, X.
MOVROOK STD <TMP
        LDX #BRD
        LDB A,X
        STB <TMP+2
        CLR A,X
        LDA <TMP+1
        STB A,X
        LDX #PL
        STA B,X
        RTS

; ==== UNMAKE: the board and the lists as before MOVE. Clobbers D, X (and W). ============================================
; TAKEBAK: the same in place, a special move by UMSPEC. It saves the 11 clocks of a call at every node.
TAKEBAK MACRO
        LDD <MOVE
        BPL .p\@
        JSR UMSPEC
        BRA .n\@
        IF H6309
.p\@    LDW <MSLOT
        LDX #BRD
        STE A,X
        STF B,X
        LDX #PL
        STA E,X
        TSTF
        BEQ .n\@
        STB F,X
        ELSE
.p\@    LDX #BRD
        LDB <MSLOT
        STB A,X
        LDA <MTO
        LDB <MCAP
        STB A,X
        BEQ .m\@
        LDX #PL
        STA B,X
.m\@    LDX #PL
        LDA <MFROM
        LDB <MSLOT
        STA B,X
        ENDIF
.n\@
        ENDM
UNMAKE  TAKEBAK
        RTS

UMSPEC  STD <GSAVE
        JSR SPKIND
        PSHS B
        LDX #BRD
        LDA <MFROM
        LDB <MSLOT
        STB A,X
        LDX #PL
        STA B,X
        LDA <MTO
        LDB ,S
        BEQ UMEP
        LDX #BRD
        LDB <MCAP               ; 0 for castling
        STB A,X
        BEQ UM2
        LDX #PL
        STA B,X
UM2     LDB ,S
        CMPB #4
        BEQ UMCAS
        LDX #CODES              ; the pawn again
        LDB <MSLOT
        LDA B,X
        ANDA #8
        ORA #1
        JSR SETSLOT
        BRA UMEND
UMEP    LDX #BRD
        CLR A,X
        LDA <MFROM
        ANDA #$70
        STA <TMP
        LDA <MTO
        ANDA #$07
        ORA <TMP
        LDB <MCAP
        STB A,X
        LDX #PL
        STA B,X
        BRA UMEND
UMCAS   JSR ROOKSQ
        EXG A,B
        JSR MOVROOK
UMEND   LDD <GSAVE
        STD <MOVE
        PULS B,PC
